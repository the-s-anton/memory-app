import { Link, usePage } from "@inertiajs/react";
import {
  Activity,
  BookOpen,
  ChartColumn,
  LayoutDashboard,
  ListTree,
  type LucideIcon,
} from "lucide-react";
import type { ComponentProps } from "react";
import {
  Sidebar,
  SidebarContent,
  SidebarGroup,
  SidebarGroupLabel,
  SidebarHeader,
  SidebarMenu,
  SidebarMenuButton,
  SidebarMenuItem,
  SidebarRail,
} from "@/components/ui/sidebar";
import type { Shell } from "@/types";
import { AccountSwitcher } from "./account-switcher";
import { SearchCommand } from "./search-command";

interface NavItem {
  title: string;
  path: string;
  icon: LucideIcon;
  // Pages below the item's path (a memory under Memories) mark it current too.
  nested?: boolean;
}

function isCurrent(url: string, item: NavItem): boolean {
  const path = url.split(/[?#]/)[0] ?? url;
  return path === item.path || (item.nested === true && path.startsWith(`${item.path}/`));
}

function NavGroup({ label, items }: { label: string; items: NavItem[] }) {
  const { url } = usePage();

  return (
    <SidebarGroup>
      <SidebarGroupLabel>{label}</SidebarGroupLabel>
      <SidebarMenu>
        {items.map((item) => (
          <SidebarMenuItem key={item.title}>
            <SidebarMenuButton asChild tooltip={item.title} isActive={isCurrent(url, item)}>
              <Link href={item.path}>
                <item.icon />
                <span>{item.title}</span>
              </Link>
            </SidebarMenuButton>
          </SidebarMenuItem>
        ))}
      </SidebarMenu>
    </SidebarGroup>
  );
}

// The sidebar-07 block: account switcher, search, the account's pages and the user menu.
export function AppSidebar({ shell, ...props }: ComponentProps<typeof Sidebar> & { shell: Shell }) {
  const { account } = shell;
  const memoryItems: NavItem[] = account
    ? [
        { title: "Overview", path: account.paths.overview, icon: LayoutDashboard },
        { title: "Memories", path: account.paths.memories, icon: BookOpen, nested: true },
        { title: "Activity", path: account.paths.activity, icon: Activity },
        { title: "Analytics", path: account.paths.analytics, icon: ChartColumn },
        { title: "Index", path: account.paths.index, icon: ListTree },
      ]
    : [];

  return (
    <Sidebar collapsible="icon" variant="inset" {...props}>
      <SidebarHeader>
        <AccountSwitcher
          account={account}
          accounts={shell.accounts}
          user={shell.user}
          newAccountPath={shell.new_account_path}
          signOutPath={shell.sign_out_path}
          productInitial={shell.product_name.charAt(0)}
        />
        {account && (
          <SearchCommand
            suggestionsPath={account.paths.suggestions}
            searchPath={account.paths.memories}
          />
        )}
      </SidebarHeader>
      <SidebarContent>
        {account && <NavGroup label="Memory" items={memoryItems} />}
        {/* Settings, members included, live in the account menu. */}
      </SidebarContent>
      <SidebarRail />
    </Sidebar>
  );
}
