module ComponentsHelper
  FOCUS_RING_CLASSES = %w[
    focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-slate-900
  ].join(" ")
  FIELD_CLASSES = %w[
    mt-1
    block
    w-full
    rounded-md
    border
    border-slate-300
    bg-white
    px-3
    py-2
    text-slate-900
    shadow-xs
    placeholder:text-slate-400
    focus:border-slate-900
    focus:outline-2
    focus:outline-slate-900
  ].join(" ")
  LABEL_CLASSES = "block text-sm font-medium text-slate-700"
  PRIMARY_BUTTON_CLASSES = [
    *%w[
      inline-flex
      cursor-pointer
      justify-center
      rounded-md
      bg-slate-900
      px-4
      py-2
      text-sm
      font-medium
      text-white
      hover:bg-slate-700
      active:bg-slate-800
      disabled:cursor-not-allowed
      disabled:opacity-50
    ],
    FOCUS_RING_CLASSES
  ].join(" ")
  SECONDARY_BUTTON_CLASSES = [
    *%w[
      inline-flex
      cursor-pointer
      justify-center
      rounded-md
      border
      border-slate-300
      bg-white
      px-4
      py-2
      text-sm
      font-medium
      text-slate-900
      hover:bg-slate-50
      active:bg-slate-100
    ],
    FOCUS_RING_CLASSES
  ].join(" ")
  LINK_CLASSES = [
    *%w[
      font-medium text-slate-900 underline underline-offset-4 hover:text-slate-600
    ],
    FOCUS_RING_CLASSES
  ].join(" ")
end
