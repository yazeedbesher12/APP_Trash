export class ApiError extends Error {
  constructor(
    public readonly status: number,
    public readonly code: string,
    message: string,
  ) {
    super(message);
  }
}

export function jsonResponse(body: unknown, status = 200): Response {
  return Response.json(body, {
    status,
    headers: {
      "cache-control": "no-store",
      "content-type": "application/json; charset=utf-8",
    },
  });
}

export async function parseJsonObject(
  request: Request,
  maximumBytes = 16_384,
): Promise<Record<string, unknown>> {
  if (request.method !== "POST") {
    throw new ApiError(405, "method_not_allowed", "POST is required");
  }
  const contentType = request.headers.get("content-type")?.toLowerCase() ?? "";
  if (!contentType.startsWith("application/json")) {
    throw new ApiError(
      415,
      "unsupported_media_type",
      "application/json is required",
    );
  }
  const declaredLength = Number(request.headers.get("content-length") ?? "0");
  if (Number.isFinite(declaredLength) && declaredLength > maximumBytes) {
    throw new ApiError(
      413,
      "payload_too_large",
      "Request payload is too large",
    );
  }
  const raw = await request.text();
  if (new TextEncoder().encode(raw).byteLength > maximumBytes) {
    throw new ApiError(
      413,
      "payload_too_large",
      "Request payload is too large",
    );
  }
  let decoded: unknown;
  try {
    decoded = JSON.parse(raw);
  } catch {
    throw new ApiError(400, "invalid_json", "Request body must be valid JSON");
  }
  if (
    decoded === null || Array.isArray(decoded) || typeof decoded !== "object"
  ) {
    throw new ApiError(
      400,
      "invalid_payload",
      "Request body must be a JSON object",
    );
  }
  return decoded as Record<string, unknown>;
}

export async function withTimeout<T>(
  operation: PromiseLike<T>,
  milliseconds = 8_000,
): Promise<T> {
  let timer: ReturnType<typeof setTimeout> | undefined;
  try {
    return await Promise.race([
      Promise.resolve(operation),
      new Promise<T>((_, reject) => {
        timer = setTimeout(
          () =>
            reject(
              new ApiError(504, "upstream_timeout", "The operation timed out"),
            ),
          milliseconds,
        );
      }),
    ]);
  } finally {
    if (timer !== undefined) clearTimeout(timer);
  }
}

export function handleError(error: unknown, endpoint: string): Response {
  if (error instanceof ApiError) {
    console.error(endpoint, error.code);
    return jsonResponse(
      { error: error.code, message: error.message },
      error.status,
    );
  }
  console.error(endpoint, "internal_error");
  return jsonResponse(
    { error: "internal_error", message: "The request could not be completed" },
    500,
  );
}
