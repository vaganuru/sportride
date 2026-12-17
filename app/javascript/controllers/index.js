import { Application } from "@hotwired/stimulus"
import ReactController from "./react_controller"
import MapController from "./map_controller"
import MapPickerController from "./map_picker_controller"
import NearbyController from "./nearby_controller"
import ToastController from "./toast_controller"

const application = Application.start()
application.debug = false
window.Stimulus = application

application.register("react", ReactController)
application.register("map", MapController)
application.register("map-picker", MapPickerController)
application.register("nearby", NearbyController)
application.register("toast", ToastController)
