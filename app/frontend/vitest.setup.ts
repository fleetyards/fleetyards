// jsdom's setPointerCapture throws NotFoundError unless the pointer is
// actually pressed, which a dispatched PointerEvent never is.
Element.prototype.setPointerCapture = function () {};

// jsdom's matchMedia evaluates against a fixed 1024px viewport, while its
// layout-free document is 0px wide. Without it the layout falls back to that
// width, which keeps every spec on the phone layout they were written for.
// @ts-expect-error -- deleting a required Window member on purpose
delete window.matchMedia;
