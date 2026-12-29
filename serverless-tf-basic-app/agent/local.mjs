// Run the agent from the IDE: real Amazon Bedrock, local file instead of S3,
// and a console log instead of DynamoDB. Usage: node local.mjs ../invoice-001.jpg
import fs from "node:fs";
import { BedrockRuntimeClient } from "@aws-sdk/client-bedrock-runtime";
import { createTools } from "./tools.mjs";
import { runAgent } from "./agent.mjs";

const file = process.argv[2] ?? "../invoice-001.jpg";
const fakeS3 = { send: async () => ({ Body: { transformToByteArray: async () => fs.readFileSync(file) } }) };
const fakeDdb = { send: async (cmd) => console.log("Would save to DynamoDB:", cmd.input.Item) };

const systemPrompt = fs.readFileSync("../terraform/prompts/system.tftpl", "utf8")
  .replaceAll("${address_target}", process.env.ADDRESS_TARGET ?? "client");

const result = await runAgent({
  bedrock: new BedrockRuntimeClient({}),
  tools: createTools({ s3: fakeS3, ddb: fakeDdb, documentId: "invoice-001" }),
  modelId: process.env.MODEL_ID ?? "us.anthropic.claude-sonnet-5-5",
  systemPrompt,
  enabledTools: ["read_document", "validate_address_format", "save_address"],
});
console.log(JSON.stringify(result, null, 2));
