-- The camera window remains in the scrolling layout and does not steal focus.
o.window({ class = "^WebcamOverlay-(small|medium|large)$", title = "^WebcamOverlay$" }, {
  no_initial_focus = true,
  no_dim = true,
})
