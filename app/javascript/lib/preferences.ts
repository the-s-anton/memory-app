// Display preferences the server reads back to render the page the same way (LayoutHelper).
// Values are fixed keywords, never user text.
const MAX_AGE = 60 * 60 * 24 * 365;
export const THEME_COOKIE = "theme";

export function rememberPreference(name: string, value: string): void {
  // biome-ignore lint/suspicious/noDocumentCookie: the Cookie Store API is missing in Firefox.
  document.cookie = `${name}=${value}; path=/; max-age=${MAX_AGE}; samesite=lax`;
}
