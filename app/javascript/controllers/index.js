import { Application } from "@hotwired/stimulus"
import ReactController from "./react_controller"
import SignupFormController from "./signup_form_controller"
import WizardController from "./wizard_controller"
import AutoSubmitController from "./auto_submit_controller"
import CityPickerController from "./city_picker_controller"
import MapController from "./map_controller"
import MapPickerController from "./map_picker_controller"
import NearbyController from "./nearby_controller"
import ToastController from "./toast_controller"
import OfflineController from "./offline_controller"
import InstallController from "./install_controller"
import SaveOfflineController from "./save_offline_controller"
import PhotoPreviewController from "./photo_preview_controller"
import DropdownController from "./dropdown_controller"
import RevealController from "./reveal_controller"
import HeroVideoController from "./hero_video_controller"
import PrintController from "./print_controller"
import CaptchaController from "./captcha_controller"
import DatepickerController from "./datepicker_controller"
import PrivateRideController from "./private_ride_controller"
import PlaceSearchController from "./place_search_controller"
import CopyController from "./copy_controller"

const application = Application.start()
application.debug = false
window.Stimulus = application

application.register("react", ReactController)
application.register("map", MapController)
application.register("map-picker", MapPickerController)
application.register("nearby", NearbyController)
application.register("toast", ToastController)
application.register("offline", OfflineController)
application.register("install", InstallController)
application.register("save-offline", SaveOfflineController)
application.register("photo-preview", PhotoPreviewController)
application.register("dropdown", DropdownController)
application.register("reveal", RevealController)
application.register("hero-video", HeroVideoController)
application.register("print", PrintController)
application.register("captcha", CaptchaController)
application.register("datepicker", DatepickerController)
application.register("private-ride", PrivateRideController)
application.register("place-search", PlaceSearchController)
application.register("copy", CopyController)
application.register("signup-form", SignupFormController)
application.register("wizard", WizardController)
application.register("auto-submit", AutoSubmitController)
application.register("city-picker", CityPickerController)
