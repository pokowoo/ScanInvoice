import { ConverseCommand } from "@aws-sdk/client-bedrock-runtime";

// A minimal tool-use loop: ask the model, run any tools it requests, repeat.
export async function runAgent({ bedrock, tools, modelId, systemPrompt, enabledTools, maxTurns = 8 }) {
  const active = enabledTools.filter((name) => tools[name]);
  const messages = [{ role: "user", content: [{ text: "Process the document." }] }];
  const trace = [];

  for (let turn = 1; turn <= maxTurns; turn++) {
    const response = await bedrock.send(new ConverseCommand({
      modelId,
      system: [{ text: systemPrompt }],
      messages,
      toolConfig: { tools: active.map((name) => ({ toolSpec: tools[name].spec })) },
      inferenceConfig: { maxTokens: 1024 },
    }));

    const message = response.output.message;
    messages.push(message);

    if (response.stopReason !== "tool_use") {
      const answer = message.content.find((c) => c.text)?.text ?? "";
      return { answer, turns: turn, trace };
    }

    const results = [];
    for (const block of message.content.filter((c) => c.toolUse)) {
      const { toolUseId, name, input } = block.toolUse;
      try {
        if (!active.includes(name)) throw new Error(`Tool ${name} is not enabled`);
        const content = await tools[name].run(input);
        trace.push({ turn, tool: name, input, status: "success" });
        results.push({ toolResult: { toolUseId, content, status: "success" } });
      } catch (error) {
        // Errors go back to the model so it can react, and into the trace so you can see them.
        trace.push({ turn, tool: name, input, status: "error", error: `${error.name}: ${error.message}` });
        results.push({ toolResult: { toolUseId, content: [{ text: `${error.name}: ${error.message}` }], status: "error" } });
      }
    }
    messages.push({ role: "user", content: results });
  }
  return { answer: "Stopped: reached maxTurns", turns: maxTurns, trace };
}
