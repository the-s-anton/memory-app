import { Link } from "@inertiajs/react";
import { ChevronsUpDown, Plus } from "lucide-react";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuLabel,
  DropdownMenuSeparator,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import {
  SidebarMenu,
  SidebarMenuButton,
  SidebarMenuItem,
  useSidebar,
} from "@/components/ui/sidebar";
import type { AccountChoice, AccountShell } from "@/types";

// The sidebar-07 team switcher: the current account, and every other account the person is in.
export function AccountSwitcher({
  account,
  accounts,
  newAccountPath,
  productInitial,
}: {
  account: AccountShell | null;
  accounts: AccountChoice[];
  newAccountPath: string;
  productInitial: string;
}) {
  const { isMobile } = useSidebar();

  return (
    <SidebarMenu>
      <SidebarMenuItem>
        <DropdownMenu>
          <DropdownMenuTrigger asChild>
            <SidebarMenuButton
              size="lg"
              aria-label="Switch account"
              className="data-[state=open]:bg-sidebar-accent data-[state=open]:text-sidebar-accent-foreground"
            >
              <div className="flex aspect-square size-8 items-center justify-center rounded-lg bg-sidebar-primary font-semibold text-sidebar-primary-foreground">
                {(account?.name ?? "").charAt(0).toUpperCase() || productInitial}
              </div>
              <div className="grid flex-1 text-left text-sm leading-tight">
                <span className="truncate font-medium">{account?.name ?? "Choose an account"}</span>
                <span className="truncate text-xs text-muted-foreground">
                  {account?.description ?? `${accounts.length} accounts`}
                </span>
              </div>
              <ChevronsUpDown className="ml-auto" />
            </SidebarMenuButton>
          </DropdownMenuTrigger>
          <DropdownMenuContent
            className="w-(--radix-dropdown-menu-trigger-width) min-w-56 rounded-lg"
            align="start"
            side={isMobile ? "bottom" : "right"}
            sideOffset={4}
          >
            <DropdownMenuLabel className="text-xs text-muted-foreground">
              Accounts
            </DropdownMenuLabel>
            {accounts.map((choice) => (
              <DropdownMenuItem key={choice.id} asChild className="gap-2 p-2">
                <Link href={choice.path} aria-current={choice.current ? "page" : undefined}>
                  <div className="flex size-6 items-center justify-center rounded-md border text-xs font-medium">
                    {choice.name.charAt(0)}
                  </div>
                  <span className="truncate">{choice.name}</span>
                  <span className="ml-auto text-xs text-muted-foreground">{choice.role}</span>
                </Link>
              </DropdownMenuItem>
            ))}
            <DropdownMenuSeparator />
            <DropdownMenuItem asChild className="gap-2 p-2">
              <Link href={newAccountPath}>
                <div className="flex size-6 items-center justify-center rounded-md border bg-transparent">
                  <Plus className="size-4" />
                </div>
                <div className="font-medium text-muted-foreground">New account</div>
              </Link>
            </DropdownMenuItem>
          </DropdownMenuContent>
        </DropdownMenu>
      </SidebarMenuItem>
    </SidebarMenu>
  );
}
