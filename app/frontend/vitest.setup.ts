// jsdom's setPointerCapture throws NotFoundError unless the pointer is
// actually pressed, which a dispatched PointerEvent never is.
Element.prototype.setPointerCapture = function () {};
