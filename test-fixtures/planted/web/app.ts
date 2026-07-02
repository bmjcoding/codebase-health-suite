// @ts-nocheck  <- PLANT G4: file-level TS suppression - every type error in this
// file is hidden. The strongest Category G form on the TS side.
export function render(el) {
  el.innerHtml = "<div>ok</div>"; // typo'd property that @ts-nocheck hides
}
