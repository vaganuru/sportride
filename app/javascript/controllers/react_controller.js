import { Controller } from "@hotwired/stimulus"
import { createElement } from "react"
import { createRoot } from "react-dom/client"
import components from "../components"

// Mounts a React component ("island") into a Hotwire page:
//   <div data-controller="react"
//        data-react-component-value="BookingWidget"
//        data-react-props-value='{"rideId":1}'></div>
// Mounting/unmounting follows Turbo navigation via Stimulus connect/disconnect.
export default class extends Controller {
  static values = { component: String, props: Object }

  connect() {
    const Component = components[this.componentValue]
    if (!Component) {
      console.error(`Unknown React component: ${this.componentValue}`)
      return
    }
    this.root = createRoot(this.element)
    this.root.render(createElement(Component, this.propsValue))
  }

  disconnect() {
    this.root?.unmount()
    this.root = null
  }
}
