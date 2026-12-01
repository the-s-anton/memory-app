// Account pages subscribe to their account's memory stream (layouts/application.html.erb) and
// morph in place when memory changes. A refresh must never lose what the person is typing, so
// form fields they have changed keep their value.
type BeforeMorphElementEvent = CustomEvent<{ newElement?: Element }>;

function isEditedField(element: EventTarget | null): boolean {
  if (element instanceof HTMLInputElement || element instanceof HTMLTextAreaElement) {
    return element.type !== "hidden" && element.value !== element.defaultValue;
  }
  if (element instanceof HTMLSelectElement) {
    return [...element.options].some((option) => option.selected !== option.defaultSelected);
  }
  return false;
}

addEventListener("turbo:before-morph-element", (event) => {
  const { newElement } = (event as BeforeMorphElementEvent).detail;
  if (newElement && isEditedField(event.target)) event.preventDefault();
});
