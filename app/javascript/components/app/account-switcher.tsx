import { Link } from "@inertiajs/react";
import {
  Check,
  ChevronsUpDown,
  LogOut,
  Monitor,
  Moon,
  Plug,
  Plus,
  Settings2,
  Sun,
} from "lucide-react";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuGroup,
  DropdownMenuItem,
  DropdownMenuLabel,
  DropdownMenuRadioGroup,
  DropdownMenuRadioItem,
  DropdownMenuSeparator,
  DropdownMenuSub,
  DropdownMenuSubContent,
  DropdownMenuSubTrigger,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import { SidebarMenu, SidebarMenuButton, SidebarMenuItem } from "@/components/ui/sidebar";
import { useTheme } from "@/lib/theme";
import type { AccountChoice, AccountShell, Theme } from "@/types";
import { SignOutForm } from "./sign-out-form";

const THEMES: { value: Theme; label: string; icon: typeof Sun }[] = [
  { value: "light", label: "Light", icon: Sun },
  { value: "dark", label: "Dark", icon: Moon },
  { value: "system", label: "System", icon: Monitor },
];

// The one menu at the top of the sidebar, like Notion's workspace menu: who is signed in, every
// account they can switch to, a new account, connecting an assistant, this account's settings,
// the theme and signing out. It opens underneath its button.
export function AccountSwitcher({
  account,
  accounts,
  user,
  newAccountPath,
  signOutPath,
  productInitial,
}: {
  account: AccountShell | null;
  accounts: AccountChoice[];
  user: { email_address: string };
  newAccountPath: string;
  signOutPath: string;
  productInitial: string;
}) {
  const { theme, setTheme } = useTheme();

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
                <span className="truncate text-xs text-muted-foreground">{user.email_address}</span>
              </div>
              <ChevronsUpDown className="ml-auto" />
            </SidebarMenuButton>
          </DropdownMenuTrigger>
          <DropdownMenuContent
            className="w-64 rounded-lg"
            align="start"
            side="bottom"
            sideOffset={4}
          >
            <DropdownMenuLabel className="truncate text-xs font-normal text-muted-foreground">
              {user.email_address}
            </DropdownMenuLabel>
            <DropdownMenuGroup>
              {accounts.map((choice) => (
                <DropdownMenuItem key={choice.id} asChild className="gap-2 p-2">
                  <Link href={choice.path} aria-current={choice.current ? "page" : undefined}>
                    <div className="flex size-6 shrink-0 items-center justify-center rounded-md border text-xs font-medium">
                      {choice.name.charAt(0).toUpperCase()}
                    </div>
                    <div className="grid min-w-0 flex-1 leading-tight">
                      <span className="truncate">{choice.name}</span>
                      <span className="truncate text-xs text-muted-foreground">
                        {choice.description}
                      </span>
                    </div>
                    {choice.current && <Check className="ml-auto" />}
                  </Link>
                </DropdownMenuItem>
              ))}
              <DropdownMenuItem asChild className="gap-2 p-2">
                <Link href={newAccountPath}>
                  <div className="flex size-6 items-center justify-center rounded-md border border-dashed">
                    <Plus className="size-4" />
                  </div>
                  <span className="text-muted-foreground">New account</span>
                </Link>
              </DropdownMenuItem>
            </DropdownMenuGroup>
            <DropdownMenuSeparator />
            {account && (
              <>
                <DropdownMenuItem asChild>
                  <Link href={account.paths.connect}>
                    <Plug />
                    Connect an assistant
                  </Link>
                </DropdownMenuItem>
                <DropdownMenuItem asChild>
                  <Link href={account.paths.settings}>
                    <Settings2 />
                    Settings
                  </Link>
                </DropdownMenuItem>
              </>
            )}
            <DropdownMenuSub>
              <DropdownMenuSubTrigger>
                <Sun className="dark:hidden" />
                <Moon className="hidden dark:block" />
                Theme
              </DropdownMenuSubTrigger>
              <DropdownMenuSubContent>
                <DropdownMenuRadioGroup
                  value={theme}
                  onValueChange={(value) => setTheme(value as Theme)}
                >
                  {THEMES.map(({ value, label, icon: Icon }) => (
                    <DropdownMenuRadioItem key={value} value={value}>
                      <Icon />
                      {label}
                    </DropdownMenuRadioItem>
                  ))}
                </DropdownMenuRadioGroup>
              </DropdownMenuSubContent>
            </DropdownMenuSub>
            <DropdownMenuSeparator />
            <SignOutForm action={signOutPath}>
              <DropdownMenuItem asChild>
                <button type="submit" className="w-full">
                  <LogOut />
                  Sign out
                </button>
              </DropdownMenuItem>
            </SignOutForm>
          </DropdownMenuContent>
        </DropdownMenu>
      </SidebarMenuItem>
    </SidebarMenu>
  );
}
