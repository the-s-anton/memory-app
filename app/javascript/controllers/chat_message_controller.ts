// Streams an assistant reply into the chat page. Adapted from RubyLLM's chat_message_controller.js
// (MIT License, Copyright (c) 2025 Carmine Paolino). Unlike RubyLLM's, it renders no Markdown:
// chunks show as plain text while streaming, and the saved reply replaces itself with
// server-rendered, sanitized HTML.
import { Controller } from "@hotwired/stimulus";

type StreamElement = Element & { templateContent?: DocumentFragment };
type StreamRender = (stream: StreamElement) => void;
type BeforeStreamRenderEvent = CustomEvent<{ render: StreamRender }>;
type BeforeMorphElementEvent = CustomEvent<{ currentElement?: Element; newElement?: Element }>;

const earlyChunks = new Map<string, DocumentFragment[]>();
const removedReplies = new Set<string>();
const chatStream = "turbo-cable-stream-source[data-chat-stream]";
let visiting = false;

addEventListener("turbo:visit", () => {
  visiting = true;
});
addEventListener("turbo:load", () => {
  visiting = false;
});

addEventListener("turbo:before-stream-render", (event) => {
  const detail = (event as BeforeStreamRenderEvent).detail;
  const render = detail.render;
  detail.render = (stream) => {
    const target = stream.getAttribute("target");
    if (stream.getAttribute("action") === "remove" && target) removedReplies.add(target);
    if (holdsRefresh(stream, render)) return;
    if (!holdsEarlyChunk(stream) && !revivesPlaceholder(stream)) render(stream);
  };
});

// A chat page refreshes whenever its stream connects, so it shows what was broadcast before it
// subscribed or while it was offline, such as a reply that failed at once.
const catchUp = '<turbo-stream action="refresh" method="morph" scroll="preserve"></turbo-stream>';

new MutationObserver((records) => {
  for (const { target } of records) {
    if (target instanceof Element && target.matches(`${chatStream}[connected]`)) {
      target.dispatchEvent(new MessageEvent("message", { data: catchUp }));
    }
  }
}).observe(document.documentElement, { subtree: true, attributeFilter: ["connected"] });

// A refresh must not wipe a reply that is streaming, nor what the person is typing.
addEventListener("turbo:before-morph-element", (event) => {
  const { newElement, currentElement: current } = (event as BeforeMorphElementEvent).detail;
  const currentElement = current ?? event.target;
  if (!(currentElement instanceof Element)) return;

  const removesStreamingReply = !newElement && currentElement.hasAttribute("data-streaming");
  if (removesStreamingReply || newElement?.hasAttribute("data-streaming")) event.preventDefault();
  if (changedDraftField(currentElement) && newElement?.id === currentElement.id) {
    event.preventDefault();
  }
});

// A sent message leaves the composer. A refresh can cancel the submission's own visit on the
// page, so the composer is cleared when the next visit ends, unless the server refused it.
let sentDraft = false;

function isDraftForm(target: EventTarget | null): boolean {
  return target instanceof HTMLFormElement && target.hasAttribute("data-chat-draft");
}

addEventListener("turbo:submit-start", (event) => {
  if (isDraftForm(event.target)) sentDraft = true;
});

addEventListener("turbo:submit-end", (event) => {
  const { success } = (event as CustomEvent<{ success?: boolean }>).detail;
  if (isDraftForm(event.target) && success === false) sentDraft = false;
});

addEventListener("turbo:load", () => {
  if (!sentDraft) return;

  sentDraft = false;
  for (const form of document.querySelectorAll<HTMLFormElement>("form[data-chat-draft]")) {
    form.reset();
  }
});

function changedDraftField(element: Element): boolean {
  if (!(element instanceof HTMLTextAreaElement || element instanceof HTMLInputElement))
    return false;
  if (sentDraft || !element.form?.hasAttribute("data-chat-draft")) return false;

  return element.value !== element.defaultValue;
}

// A chunk can arrive before its message is on the page; keep it until the message connects.
function holdsEarlyChunk(stream: StreamElement): boolean {
  const target = stream.getAttribute("target");
  if (stream.getAttribute("action") !== "append" || !target?.endsWith("_stream")) return false;
  if (document.getElementById(target)) return false;
  if (document.getElementById(target.replace(/_stream$/, "_content"))) return true;

  if (stream.templateContent) {
    earlyChunks.set(target, [...(earlyChunks.get(target) ?? []), stream.templateContent]);
  }
  return true;
}

function revivesPlaceholder(stream: StreamElement): boolean {
  const incoming = stream.templateContent?.firstElementChild;
  if (!incoming?.hasAttribute("data-streaming")) return false;

  return document.getElementById(incoming.id) !== null || removedReplies.has(incoming.id);
}

// Turbo drops a refresh that arrives during a visit, so a chat page refreshes once it ends.
function holdsRefresh(stream: StreamElement, render: StreamRender): boolean {
  if (stream.getAttribute("action") !== "refresh" || !visiting) return false;
  if (!document.querySelector(chatStream)) return false;

  addEventListener("turbo:load", () => render(stream), { once: true });
  return true;
}

export default class extends Controller<HTMLElement> {
  static targets = ["source"];

  declare readonly sourceTarget: HTMLElement;
  declare readonly hasSourceTarget: boolean;

  private observer?: MutationObserver;
  private frame = 0;

  sourceTargetConnected(source: HTMLElement): void {
    this.observer = new MutationObserver(() => this.scheduleOrder());
    this.observer.observe(source, { childList: true });
    for (const chunk of earlyChunks.get(source.id) ?? []) source.append(chunk);
    earlyChunks.delete(source.id);
    this.order();
  }

  sourceTargetDisconnected(): void {
    this.observer?.disconnect();
    cancelAnimationFrame(this.frame);
  }

  private scheduleOrder(): void {
    this.frame ||= requestAnimationFrame(() => this.order());
  }

  // Chunks arrive as numbered spans; drop repeats and put them back in sequence.
  private order(): void {
    this.frame = 0;
    if (!this.hasSourceTarget) return;

    const seen = new Set<string>();
    for (const chunk of this.chunks()) {
      const seq = chunk.dataset.seq ?? "";
      if (seen.has(seq)) chunk.remove();
      seen.add(seq);
    }

    const chunks = this.chunks();
    const sorted = [...chunks].sort((a, b) => Number(a.dataset.seq) - Number(b.dataset.seq));
    if (sorted.some((chunk, index) => chunk !== chunks[index])) this.sourceTarget.append(...sorted);
  }

  private chunks(): HTMLElement[] {
    return [...this.sourceTarget.querySelectorAll<HTMLElement>(":scope > [data-seq]")];
  }
}
