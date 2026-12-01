import { Form, Link, usePage } from "@inertiajs/react";
import {
  Activity,
  BookOpen,
  LayoutDashboard,
  ListTree,
  type LucideIcon,
  Search,
  Settings2,
  Users,
  Wrench,
} from "lucide-react";
import type { ComponentProps } from "react";
import { Label } from "@/components/ui/label";
import {
  Sidebar,
  SidebarContent,
  SidebarFooter,
  SidebarGroup,
  SidebarGroupContent,
  SidebarGroupLabel,
  SidebarHeader,
  SidebarInput,
  SidebarMenu,
  SidebarMenuButton,
  SidebarMenuItem,
  SidebarRail,
} from "@/components/ui/sidebar";
import type { Shell } from "@/types";
import { AccountSwitcher } from "./account-switcher";
import { NavUser } from "./nav-user";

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
        { title: "Maintenance", path: account.paths.maintenance, icon: Wrench },
        { title: "Index", path: account.paths.index, icon: ListTree },
      ]
    : [];
  const accountItems: NavItem[] = account
    ? [
        ...(account.paths.members
          ? [{ title: "Members", path: account.paths.members, icon: Users }]
          : []),
        { title: "Settings", path: account.paths.settings, icon: Settings2 },
      ]
    : [];

  return (
    <Sidebar collapsible="icon" variant="inset" {...props}>
      <SidebarHeader>
        <AccountSwitcher
          account={account}
          accounts={shell.accounts}
          newAccountPath={shell.new_account_path}
          productInitial={shell.product_name.charAt(0)}
        />
        {account && (
          <Form action={account.paths.memories} method="get" role="search">
            <SidebarGroup className="py-0 group-data-[collapsible=icon]:hidden">
              <SidebarGroupContent className="relative">
                <Label htmlFor="sidebar-search" className="sr-only">
                  Search memory
                </Label>
                <SidebarInput
                  id="sidebar-search"
                  name="q"
                  placeholder="Search memory"
                  className="pl-8"
                />
                <Search className="pointer-events-none absolute top-1/2 left-2 size-4 -translate-y-1/2 opacity-50 select-none" />
              </SidebarGroupContent>
            </SidebarGroup>
          </Form>
        )}
      </SidebarHeader>
      <SidebarContent>
        {account && <NavGroup label="Memory" items={memoryItems} />}
        {account && <NavGroup label="Account" items={accountItems} />}
      </SidebarContent>
      <SidebarFooter>
        <NavUser
          user={shell.user}
          settingsPath={account?.paths.settings ?? null}
          signOutPath={shell.sign_out_path}
        />
      </SidebarFooter>
      <SidebarRail />
    </Sidebar>
  );
}
