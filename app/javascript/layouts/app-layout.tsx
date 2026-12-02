import { Head, Link, usePage } from "@inertiajs/react";
import { Fragment, type ReactNode, useEffect } from "react";
import { toast } from "sonner";
import { AppSidebar } from "@/components/app/app-sidebar";
import { ModeToggle } from "@/components/app/mode-toggle";
import {
  Breadcrumb,
  BreadcrumbItem,
  BreadcrumbLink,
  BreadcrumbList,
  BreadcrumbPage,
  BreadcrumbSeparator,
} from "@/components/ui/breadcrumb";
import { Button } from "@/components/ui/button";
import { Separator } from "@/components/ui/separator";
import { SidebarInset, SidebarProvider, SidebarTrigger } from "@/components/ui/sidebar";
import { Toaster } from "@/components/ui/sonner";
import { TooltipProvider } from "@/components/ui/tooltip";
import { useLiveRefresh } from "@/lib/live";
import { ThemeProvider } from "@/lib/theme";
import type { Breadcrumb as Crumb, SharedProps } from "@/types";

// The signed-in shell: the design system's dashboard-01 layout (inset sidebar, site header) with
// the sidebar-07 navigation. Mobile first: the sidebar is a sheet on phones, collapses to icons
// on tablets and desktops, and remembers its state.
export function AppLayout({
  title,
  breadcrumbs,
  children,
}: {
  title: string;
  breadcrumbs: Crumb[];
  children: ReactNode;
}) {
  const { props, flash } = usePage<SharedProps>();
  const { shell } = props;
  const account = shell.account;
  useLiveRefresh(account?.live_stream);

  useEffect(() => {
    if (typeof flash.notice === "string") toast.success(flash.notice);
    if (typeof flash.alert === "string") toast.error(flash.alert);
  }, [flash]);

  const trail: Crumb[] = account
    ? [{ label: account.name, path: account.paths.overview }, ...breadcrumbs]
    : breadcrumbs;

  return (
    <ThemeProvider initial={shell.theme}>
      <TooltipProvider delayDuration={0}>
        <Head title={[title, shell.product_name].join(" · ")} />
        <SidebarProvider defaultOpen={shell.sidebar_open}>
          <AppSidebar shell={shell} />
          {/* The content panel floats beside the sidebar, so it gets the card surface's border. */}
          <SidebarInset className="md:border">
            <header className="sticky top-0 z-10 flex h-14 shrink-0 items-center gap-2 border-b bg-background/95 backdrop-blur supports-backdrop-filter:bg-background/80 md:rounded-t-xl">
              <div className="flex w-full min-w-0 items-center gap-1 px-4 lg:gap-2 lg:px-6">
                <SidebarTrigger className="-ml-1" aria-label="Toggle sidebar" />
                <Separator
                  orientation="vertical"
                  className="mx-2 data-[orientation=vertical]:h-4"
                />
                <Breadcrumb className="min-w-0 overflow-hidden">
                  <BreadcrumbList className="flex-nowrap">
                    {trail.map((crumb, index) => {
                      const last = index === trail.length - 1;
                      // Phones show only the current page; wider screens show the whole trail.
                      const hidden = last ? "" : "hidden lg:inline-flex";
                      return (
                        // biome-ignore lint/suspicious/noArrayIndexKey: a trail's position is its identity.
                        <Fragment key={`${crumb.label}-${index}`}>
                          <BreadcrumbItem className={`min-w-0 ${hidden}`}>
                            {last || !crumb.path ? (
                              <BreadcrumbPage className="truncate">{crumb.label}</BreadcrumbPage>
                            ) : (
                              <BreadcrumbLink asChild className="truncate">
                                <Link href={crumb.path}>{crumb.label}</Link>
                              </BreadcrumbLink>
                            )}
                          </BreadcrumbItem>
                          {!last && <BreadcrumbSeparator className="hidden lg:block" />}
                        </Fragment>
                      );
                    })}
                  </BreadcrumbList>
                </Breadcrumb>
                <div className="ml-auto flex shrink-0 items-center gap-2">
                  {account && (
                    <Button variant="outline" size="sm" asChild className="hidden lg:inline-flex">
                      <Link href={account.paths.connect}>Connect assistant</Link>
                    </Button>
                  )}
                  <ModeToggle />
                </div>
              </div>
            </header>
            <div className="@container/main flex flex-1 flex-col">{children}</div>
          </SidebarInset>
        </SidebarProvider>
        <Toaster position="top-center" />
      </TooltipProvider>
    </ThemeProvider>
  );
}
