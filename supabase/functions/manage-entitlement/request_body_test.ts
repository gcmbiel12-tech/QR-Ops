import { readJsonBody, RequestBodyTooLargeError } from "./request_body.ts";

Deno.test("accepts a JSON object at the request size limit", async () => {
  const prefix = '{"ok":true}';
  const body = prefix + " ".repeat(16 * 1024 - prefix.length);
  const parsed = await readJsonBody(
    new Request("http://localhost", {
      method: "POST",
      body,
    }),
  );
  if (parsed.ok !== true) throw new Error("Expected parsed object");
});

Deno.test("rejects a request larger than 16 KiB", async () => {
  const body = JSON.stringify({ value: "x".repeat(16 * 1024) });
  try {
    await readJsonBody(
      new Request("http://localhost", {
        method: "POST",
        body,
      }),
    );
    throw new Error("Expected oversized body to be rejected");
  } catch (error) {
    if (!(error instanceof RequestBodyTooLargeError)) throw error;
  }
});

Deno.test("preserves size-limit error when stream cancellation fails", async () => {
  const stream = new ReadableStream<Uint8Array>({
    start(controller) {
      controller.enqueue(new Uint8Array(16 * 1024 + 1));
    },
    cancel() {
      throw new Error("simulated cancellation failure");
    },
  });
  try {
    await readJsonBody(
      new Request("http://localhost", {
        method: "POST",
        body: stream,
        // @ts-ignore RequestInit duplex is required by some runtimes.
        duplex: "half",
      }),
    );
    throw new Error("Expected oversized body to be rejected");
  } catch (error) {
    if (!(error instanceof RequestBodyTooLargeError)) throw error;
  }
});

Deno.test("rejects non-object and malformed JSON bodies", async () => {
  for (const body of ["null", "[]", '"text"', "{"]) {
    try {
      await readJsonBody(
        new Request("http://localhost", {
          method: "POST",
          body,
        }),
      );
      throw new Error(`Expected body to be rejected: ${body}`);
    } catch (error) {
      if (error instanceof Error && error.message.startsWith("Expected body")) {
        throw error;
      }
    }
  }
});
