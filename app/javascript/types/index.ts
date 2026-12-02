// Props the Rails controllers send (LayoutHelper#shell_props and the *_props helpers). Every path
// comes from a Rails route helper; pages never build URLs.

export type Theme = "light" | "dark" | "system";

export interface AccountChoice {
  id: string;
  name: string;
  description: string;
  role: string;
  path: string;
  current: boolean;
}

export interface AccountShell {
  id: string;
  name: string;
  description: string;
  personal: boolean;
  paths: {
    overview: string;
    memories: string;
    skills: string;
    suggestions: string;
    activity: string;
    analytics: string;
    index: string;
    settings: string;
    connect: string;
  };
  live_stream: string;
}

export interface Shell {
  product_name: string;
  user: { email_address: string; initials: string };
  theme: Theme;
  sidebar_open: boolean;
  sign_out_path: string;
  new_account_path: string;
  accounts: AccountChoice[];
  account: AccountShell | null;
}

export interface SharedProps {
  shell: Shell;
  errors: Record<string, string | string[]>;
  [key: string]: unknown;
}

export interface MemoryLink {
  title: string;
  path: string;
}

export interface MemoryItem extends MemoryLink {
  id: string;
  slug: string;
  kind: string;
  kind_label: string;
  summary: string;
  updated_at: string;
  updated_ago: string;
}

export interface Change {
  id: string;
  status: "applied" | "rejected" | "pending";
  status_label: string;
  kind: "create" | "append" | "edit" | "merge" | "archive" | null;
  kind_label: string | null;
  memory: MemoryLink | null;
  target_slug: string | null;
  origin: string;
  origin_label: string;
  created_at: string;
  created_ago: string;
  reason: string | null;
  submitted: string | null;
  source_url: string | null;
  version_path: string | null;
}

export interface Pagination {
  page: number;
  last: number;
  previous_path: string | null;
  next_path: string | null;
}

export interface Filter {
  value: string | null;
  label: string;
  current: boolean;
  path: string;
  count?: number;
}

export interface AssistantSetup {
  prompt: string;
  product_name: string;
  email_address: string;
  connected: boolean;
  assistant_name: string | null;
  mcp_url: string;
  account_mcp_url: string;
  claude_connectors_url: string;
  chatgpt_plugins_url: string;
  cursor_install_url: string;
  claude_code_command: string;
  codex_command: string;
  json_config: string;
}

export interface Breadcrumb {
  label: string;
  path?: string;
}

// Every settings section receives the section navigation.
export interface SettingsProps extends SharedProps {
  sections: { label: string; path: string }[];
}

export interface SkillItem {
  name: string;
  description: string;
  category: string;
  category_label: string;
  from_library: boolean;
  path: string;
}

export interface LibrarySkill {
  name: string;
  description: string;
  category: string;
  category_label: string;
  added: boolean;
  path: string;
}

export interface LibrarySkillPage extends LibrarySkill {
  content_html: string;
  license: string;
  repository: string;
  upstream_url: string;
  add_path: string;
  skill_path: string | null;
}

export interface SkillCategory {
  value: string | null;
  label: string;
  count: number;
}

export interface SkillSuggestion {
  name: string;
  description: string;
  category_label: string;
  library: boolean;
  path: string;
}

export interface SkillPage extends SkillItem {
  content_html: string;
  creator: string | null;
  updated_at: string;
  updated_ago: string;
  download_path: string;
  destroy_path: string;
}
