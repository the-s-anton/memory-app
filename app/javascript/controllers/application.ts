import { Application } from "@hotwired/stimulus";

export const application = Application.start();
application.debug = import.meta.env.DEV;
