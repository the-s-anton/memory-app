import { Head, Link, usePage } from "@inertiajs/react";
import { Fragment, type ReactNode, useEffect } from "react";
import { toast } from "sonner";
import { AppSidebar } from "@/components/app/app-sidebar";
import {
  Breadcrumb,
  BreadcrumbItem,
  BreadcrumbLink,
  BreadcrumbList,
  BreadcrumbPage,
  BreadcrumbSeparator,
} from "@/components/ui/breadcrumb";
import { Separator } from "@/components/ui/separator";
import { SidebarInset, SidebarProvider, SidebarTrigger } from "@/components/ui/sidebar";
import { Toaster } from "@/components/ui/sonner";
import { TooltipProvider } from "@/components/ui/tooltip";
import { useLiveRefresh } from "@/lib/live";
import { ThemeProvider } from "@/lib/theme";
import type { Breadcrumb as Crumb, SharedProps } from "@/types";

// The signed-in shell: the design system's dashboard-01 layout (inset sidebar, site header) with
// the sidebar-07 navigation. Mobile first: the sidebar is a sheet on phones, collapses to icons
// on tablets and desktops, and remembers its state. The header row holds the breadcrumbs and the
// page's own actions.
export function AppLayout({
  title,
  breadcrumbs,
  actions,
  children,
}: {
  title: string;
  breadcrumbs: Crumb[];
  actions?: ReactNode;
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

  // The trail starts at the section: the account menu in the sidebar already names the account.
  const trail: Crumb[] = breadcrumbs;

  return (
    <ThemeProvider initial={shell.theme}>
      <TooltipProvider delayDuration={0}>
        <Head title={[title, shell.product_name].join(" · ")} />
        {/* From tablets up the shell fills the window and only the panel's content scrolls, so the
            panel keeps its rounded frame and header in place; phones scroll the page. */}
        <SidebarProvider defaultOpen={shell.sidebar_open} className="md:h-svh md:overflow-hidden">
          <AppSidebar shell={shell} />
          {/* The content panel floats beside the sidebar, so it gets the card surface's border. */}
          <SidebarInset className="md:overflow-hidden md:border">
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
                      const hidden = last ? "" : "hidden sm:inline-flex";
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
                          {!last && <BreadcrumbSeparator className="hidden sm:block" />}
                        </Fragment>
                      );
                    })}
                  </BreadcrumbList>
                </Breadcrumb>
                {actions && (
                  <div className="ml-auto flex shrink-0 items-center gap-2">{actions}</div>
                )}
              </div>
            </header>
            {/* scroll-region: Inertia remembers and resets this element's scroll between visits. */}
            <div
              scroll-region=""
              className="@container/main flex flex-1 flex-col md:min-h-0 md:overflow-y-auto"
            >
              {children}
            </div>
          </SidebarInset>
        </SidebarProvider>
        <Toaster position="top-center" />
      </TooltipProvider>
    </ThemeProvider>
  );
}
