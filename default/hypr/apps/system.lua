-- Prevent idle while a designated window is open.
o.window({ tag = "noidle" }, { idle_inhibit = "always" })

-- Omasnap stays responsive while opening large images.
o.window("omaview", { no_anim = true })
