import { Application } from "@hotwired/stimulus"
import ReactController from "./react_controller"

const application = Application.start()
application.debug = false
window.Stimulus = application

application.register("react", ReactController)
