import { NextResponse } from "next/server";
import { ZodError } from "zod";

export function errorResponse(
  status: number,
  code: string,
  message: string
) {
  return NextResponse.json(
    {
      error: {
        code,
        message,
      },
    },
    { status }
  );
}

export function zodErrorResponse(err: ZodError) {
  const first = err.issues[0];
  const message = first?.message ?? "Input tidak valid.";
  return errorResponse(400, "INVALID_INPUT", message);
}
