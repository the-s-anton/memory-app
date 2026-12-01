import { type ClassValue, clsx } from "clsx";
import { twMerge } from "tailwind-merge";

export function cn(...inputs: ClassValue[]): string {
  return twMerge(clsx(inputs));
}

// Rails sends a model's errors as arrays of messages; Inertia's own errors are single strings.
export function errorMessage(error: string | string[] | undefined): string | undefined {
  return Array.isArray(error) ? error.join(", ") : error;
}
