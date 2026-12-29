import http from "node:http";
import { S3Client } from "@aws-sdk/client-s3";
import { BedrockRuntimeClient } from "@aws-sdk/client-bedrock-runtime";
import { DynamoDBClient } from "@aws-sdk/client-dynamodb";
import { DynamoDBDocumentClient } from "@aws-sdk/lib-dynamodb";
import { createTools } from "./tools.mjs";
import { runAgent } from "./agent.mjs";

const s3 = new S3Client({});
const bedrock = new BedrockRuntimeClient({});
const ddb = DynamoDBDocumentClient.from(new DynamoDBClient({}));

const server = http.createServer((req, res) => {
  if (req.method !== "POST") return res.writeHead(405).end();
  let body = "";
  req.on("data", (chunk) => (body += chunk));
  req.on("end", async () => {
    try {
      const { documentId, modelId, systemPrompt, enabledTools, maxTurns } = JSON.parse(body || "{}");
      const tools = createTools({
        s3, ddb, documentId,
        bucket: process.env.SRC_BUCKET,
        table: process.env.TABLE_NAME,
      });
      const result = await runAgent({ bedrock, tools, modelId, systemPrompt, enabledTools, maxTurns });
      res.writeHead(200, { "Content-Type": "application/json" });
      res.end(JSON.stringify({ documentId, modelId, ...result }));
    } catch (error) {
      console.error("Agent error:", error);
      res.writeHead(500, { "Content-Type": "application/json" });
      res.end(JSON.stringify({ error: `${error.name}: ${error.message}` }));
    }
  });
});

server.listen(8080, () => console.log("Agent listening on port 8080"));
