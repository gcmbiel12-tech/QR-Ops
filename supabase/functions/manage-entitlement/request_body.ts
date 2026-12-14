const MAX_REQUEST_BODY_BYTES = 16 * 1024;

export class RequestBodyTooLargeError extends Error {
  constructor() {
    super("request_too_large");
    this.name = "RequestBodyTooLargeError";
  }
}

export async function readJsonBody(
  request: Request,
): Promise<Record<string, unknown>> {
  const reader = request.body?.getReader();
  if (!reader) throw new Error("missing_request_body");

  const chunks: Uint8Array[] = [];
  let totalBytes = 0;
  while (true) {
    const { done, value } = await reader.read();
    if (done) break;
    totalBytes += value.byteLength;
    if (totalBytes > MAX_REQUEST_BODY_BYTES) {
      try {
        await reader.cancel();
      } catch {
        // Preserve the size-limit error even if stream cancellation fails.
      }
      throw new RequestBodyTooLargeError();
    }
    chunks.push(value);
  }

  const bytes = new Uint8Array(totalBytes);
  let offset = 0;
  for (const chunk of chunks) {
    bytes.set(chunk, offset);
    offset += chunk.length;
  }

  const parsed: unknown = JSON.parse(new TextDecoder().decode(bytes));
  if (parsed === null || typeof parsed !== "object" || Array.isArray(parsed)) {
    throw new Error("invalid_request_body");
  }
  return parsed as Record<string, unknown>;
}
