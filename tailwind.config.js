module.exports = {
  content: [
    "./app/views/**/*.html.erb",
    "./app/helpers/**/*.rb",
    "./app/javascript/**/*.{js,jsx}"
  ],
  theme: {
    extend: {
      fontFamily: {
        display: [ "Archivo", "system-ui", "sans-serif" ]
      },
      colors: {
        ink: "#17202B",
        saffron: { DEFAULT: "#F29A1F", dark: "#A3540A", light: "#FDF1E0" },
        stone: "#EDEFEA",
        brand: { 50: "#fff7ed", 100: "#ffedd5", 500: "#f97316", 600: "#ea580c", 700: "#c2410c" }
      }
    }
  },
  plugins: [require("@tailwindcss/forms")]
}
