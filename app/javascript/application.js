import "@hotwired/turbo-rails"
import { Application } from "@hotwired/stimulus"
import ServerPingController from "./controllers/server_ping_controller"
import CopyConfigController from "./controllers/copy_config_controller"

const Stimulus = Application.start()
Stimulus.register("server-ping", ServerPingController)
Stimulus.register("copy-config", CopyConfigController)
