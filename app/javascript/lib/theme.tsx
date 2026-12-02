import { type LucideIcon, Monitor, Moon, Sun } from "lucide-react";
import { createContext, type ReactNode, useCallback, useContext, useState } from "react";
import type { Theme } from "@/types";
import { rememberPreference, THEME_COOKIE } from "./preferences";

// Light, dark or system. The server renders <html data-theme> from the cookie, so the page never
// flashes; choosing a theme updates both at once. Tailwind's dark: variant reads data-theme.
interface ThemeState {
  theme: Theme;
  setTheme: (theme: Theme) => void;
}

export const THEMES: { value: Theme; label: string; icon: LucideIcon }[] = [
  { value: "light", label: "Light", icon: Sun },
  { value: "dark", label: "Dark", icon: Moon },
  { value: "system", label: "System", icon: Monitor },
];

const ThemeContext = createContext<ThemeState | null>(null);

export function ThemeProvider({ initial, children }: { initial: Theme; children: ReactNode }) {
  const [theme, setThemeState] = useState<Theme>(initial);
  const setTheme = useCallback((next: Theme) => {
    document.documentElement.dataset.theme = next;
    rememberPreference(THEME_COOKIE, next);
    setThemeState(next);
  }, []);

  return <ThemeContext value={{ theme, setTheme }}>{children}</ThemeContext>;
}

export function useTheme(): ThemeState {
  const state = useContext(ThemeContext);
  if (!state) throw new Error("useTheme needs a ThemeProvider");
  return state;
}
