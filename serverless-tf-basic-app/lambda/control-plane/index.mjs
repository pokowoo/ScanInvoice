import {
  LambdaMicrovmsClient,
  RunMicrovmCommand,
  CreateMicrovmAuthTokenCommand,
  TerminateMicrovmCommand
} from "@aws-sdk/client-lambda-microvms";

const client = new LambdaMicrovmsClient({});
const REGION = process.env.AWS_REGION;

// Agent settings come from Terraform through these environment variables.
const agentConfig = {
  modelId: process.env.MODEL_ID,
  systemPrompt: process.env.SYSTEM_PROMPT,
  enabledTools: JSON.parse(process.env.ENABLED_TOOLS),
  maxTurns: Number(process.env.MAX_TURNS),
};

const connector = (name) =>
  `arn:aws:lambda:${REGION}:aws:network-connector:aws-network-connector:${name}`;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function processDocument(documentId) {
  const run = await client.send(new RunMicrovmCommand({
    imageIdentifier: process.env.MICROVM_IMAGE_ARN,
    imageVersion: process.env.MICROVM_IMAGE_VERSION,
    executionRoleArn: process.env.MICROVM_EXECUTION_ROLE_ARN,
    ingressNetworkConnectors: [connector("ALL_INGRESS")],
    egressNetworkConnectors: [connector("INTERNET_EGRESS")],
    idlePolicy: { autoResumeEnabled: true, maxIdleDurationSeconds: 900, suspendedDurationSeconds: 300 }
  }));

  const microvmId = run.microvmId;
  try {
    const { authToken } = await client.send(new CreateMicrovmAuthTokenCommand({
      microvmIdentifier: microvmId,
      expirationInMinutes: 10,
      allowedPorts: [{ allPorts: {} }]
    }));

    // Retry only while the endpoint is coming up. Never re-run a finished agent call.
    for (let attempt = 1; attempt <= 15; attempt++) {
      try {
        const response = await fetch(`https://${run.endpoint}/`, {
          method: "POST",
          headers: { "Content-Type": "application/json", "X-aws-proxy-auth": authToken["X-aws-proxy-auth"] },
          body: JSON.stringify({ documentId, ...agentConfig })
        });
        if (![502, 503, 504].includes(response.status)) {
          const result = await response.json();
          console.log("Agent result:", JSON.stringify(result, null, 2));
          return result;
        }
      } catch (error) {
        console.log(`MicroVM not reachable yet (attempt ${attempt}): ${error.message}`);
      }
      await sleep(2000);
    }
    throw new Error("MicroVM endpoint never became reachable");
  } finally {
    await client.send(new TerminateMicrovmCommand({ microvmIdentifier: microvmId }));
  }
}

export const handler = async (event) => {
  const records = event.Records ?? [{ body: JSON.stringify(event) }];
  for (const record of records) {
    const { documentId } = JSON.parse(record.body);
    console.log("Processing document:", documentId, "with model", agentConfig.modelId);
    await processDocument(documentId);
  }
  return { statusCode: 200 };
};
