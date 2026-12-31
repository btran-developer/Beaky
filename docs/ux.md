# How Beaky should feel to use

Ten rules for everything a person sees or does in Beaky. A new feature follows all of them before it is done, and so does a change to an old one. If one has to be broken, the pull request says which and why.

They come from the UX review of 30 December 2026, which compared Beaky 2.7.0 with [Apple's Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/), [Nielsen Norman Group's heuristics](https://www.nngroup.com/articles/ten-usability-heuristics/) and [WCAG 2.2](https://www.w3.org/TR/WCAG22/).

1. **What removes something can be undone** with Command Z, through `offerUndo`. If it truly can't be, Beaky asks first and says exactly what goes.
2. **Leaving a screen never throws work away.** Escape, Back and Command W all keep it.
3. **Keys mean what they mean in every Mac app.** While you type, they belong to the text.
4. **Every action has a visible way in.** A right-click and a shortcut are extras.
5. **Each screen has one main button,** always at the same end of its row, which is the left. Return never picks something that destroys.
6. **A message shows where you are:** in the window if you acted there, and outside it if you didn't. It leaves by itself, and nothing important is only in a message. `MessagePlace` decides.
7. **It works without a mouse, and without seeing the screen.** Every control has a spoken name, and every warning is announced.
8. **One thing has one name** in the window, the menus, Settings and the manual.
9. **A good default comes before a setting.** A new setting needs a reason why people would want it different.
10. **A new feature doesn't make the list busier.** It shows when it is useful, or lives behind "More".

## Where Beaky doesn't keep them yet

Known gaps. Don't add to them, and take a line out when it is fixed.

- Return forgets a risky command that you are about to paste (rule 5).
- VoiceOver is not told about warnings and messages, and the manual can't be used from the keyboard (rule 7).
- "Paste in order" is called "Gathering" on the small note outside the window, and "As a row" is also "as a table row" (rule 8).

## Different from Apple on purpose

- The menu bar icon opens a window, since the list needs more room than a menu has.
- Buttons have capitals like a sentence, not Like a Title.
- The pointer is a hand over buttons.
- The menu bar icon is in color, because the penguin is Beaky.
- The main button is on the left. Apple puts it on the right.
