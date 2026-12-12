# Honeycomb for WoW: test steps (stages 2–7)

No test image or file is needed. Use **Retail or Forever**: the addon is installed in both.
Log in, or type `/reload` if you're already in. In the AddOns list it's **Honeycomb**.
If anything looks off or a red Lua error box appears, a screenshot is perfect.

## A. Opening and the first match

1. Type `/honeycomb` or `/hcb`. The Honeycomb window opens with green felt, a "Rules:" strip on top,
   an empty board, "Press Start Match to play." and a row of buttons at the bottom.
   A welcome or time-of-day banner shows over the board for about 3 seconds.
2. Press Escape: it closes. Open it again from **WoW's addon menu** (the addon button
   near the minimap).
3. Drag the window by its title bar to move it.
4. Click **Start Match**. You'll hear the shuffle sound. Your 5 cards turn over one by one
   on the left; the opponent's 5 SoliBee backs sit on the right. A banner says who moves first
   (and the rules, if any).
5. On your turn, **click** a card (blue outline), then an empty cell. It lands with a snap.
6. Next turn, **drag** a card onto an empty cell instead.
7. When a card captures: it pops bigger for a moment; its capturing numbers glow gold
   for half a second (Honey Mode); captured cards then flip and change color (black = yours,
   red = theirs). Symmetry, Math Bee, Queen's Fall and combos show a banner first.
8. The opponent waits about 2.5 seconds before each move.
9. Play to the end. The status says You Win! / You Lose / Tie!, and the victory sound
   plays when you win. About 1.5 seconds later a box shows the result with **New Game**
   and **Rematch** (and **Steal a Card** after some wins).

## B. Rules and opponents

1. Click **Rules**. Pick an opponent (Baby Bee, Honey Bee, Queen Bee, Killer Bee).
2. Hover a rule to read it. Set rules to **Play** (up to 4), **–** (roulette) or **Ban**.
   Try banning everything: the "silly bee" warning appears.
3. Click **OK**. The Rules strip shows your picks. Start a match: those rules are active.
4. Worth a look:
   - **Clear Skies:** the opponent's cards turn face up after yours.
   - **Hierarchy / Frenzy:** the card you must play has a thick yellow border.
   - **Nectar Exchange:** after the deal, two cards light up and glide across.
   - **Capped Brood:** each side's first card goes down face down and turns over 3 turns later, with a "Hive Swarms!" banner.
   - **Pollination / Smoked Out:** "+1"/"-1" appears on cards of the chosen suit.
   - **Swarm to the Death:** a draw restarts the match with the cards each side owns.
5. Against **Killer Bee** the Hint button is gone (like the app).

## C. Hint, Undo, Quit

1. On your turn click **Hint**: a card and a cell get a gold outline for 2 seconds.
2. Play a card, wait for the opponent, then click **Undo**: both moves go away.
3. During a match the middle button says **Quit Match**. Click it: it asks first, and
   quitting counts as a loss.

## D. After a win: stealing and Rematch

1. Win a match where you captured an opponent card you don't own. Click **Steal a Card**.
2. Stealable cards get a yellow border. **Double-click** one, confirm, and the box says
   "Card added to card bank."
3. Click **Rematch**: same opponent cards and rules, and the other side moves first.
4. **Change Deck:** after any match (win, lose or tie) the result box has **Change Deck** on
   its own row under the other buttons. Click it: Manage Decks opens and the box goes away.
   Pick a different deck and close Manage Decks: the box comes back. **Rematch** plays your
   new deck. With **No Stress Mode** on, the box has no Change Deck button.
5. **Rules bar:** the "Rules:" box at the top is a dark box with round corners, centred, just
   wide enough for its words. With many rules (pick lots in Rules) it grows, and stops at
   the window's width.

## E. Manage Decks

1. Click **Manage Decks**. Your saved decks are on the left, your Card Bank on the right.
2. Click a bank card to mark it a favorite (red heart). Try the star, suit and Favorites filters.
3. Type a number (or "A") in a box on the search card: matching cards come first; close
   ones are dimmed.
4. Click **Create** on an empty slot: name the deck, click 5 cards, then **Save Deck**.
   Try two 5★ cards: it refuses with a message. Click **Set Active**: your next match deals that deck.
5. **Start Over** asks first, then gives you a fresh starter deck.

## F. Options and Stats

1. Click **Options**. Try **Sound Effects** off (silence), **Manually Dismiss Banners**
   (banners stay until clicked), **No Stress Mode** (next match deals you a strong random deck,
   no stealing), **Honey Mode** off (no gold glow or flavor banners), **Hide Hint Button**,
   **Hide the Bee** (no faint bee behind the board, Manage Decks and Stats).
2. **View Stats** opens Honeycomb Stats. **Reset Stats** asks first.
3. **Background:** in Options, a row of seven squares. Hover each: Felt Green, Crimson,
   Royal Blue, Charcoal, Desert, Transparent (grey checkerboard), Custom Felt Color (+).
   Click Crimson: a gold ring moves to it and its name shows. **Cancel**: the felt is still
   green. Click Crimson again and **OK**: the felt is crimson. Try the other colours.
4. **Transparent:** pick it and press OK. The felt and the window's dark fill go; the world
   shows behind the cards. The border and title bar stay, and you can still drag the window.
   "You", the opponent's name and "Your turn" have a dark outline. Pick a colour again:
   the outline goes.
5. **Custom:** click the + square. WoW's colour picker opens on a purple. Pick a colour: the
   + square changes. Press the picker's **Cancel**: it goes back. Pick again, press the
   picker's OK, then Options' **OK**: the felt is your colour. `/reload`: it stays.
6. **Felt Vignette:** the felt is a little darker at the edges and corners than in the middle
   (on from the start). In Options, untick **Felt Vignette** and press OK: the felt is flat.
   Tick it again. Pick Transparent: the switch turns grey but keeps its tick, and after OK
   there are no dark edges over the world. Pick a colour: the switch works and the edges return.
7. **Card Back:** face-down cards (the opponent's hand, the deal) show the **Rainbow Bee**.
   In Options, top right, two little cards: Rainbow Bee (gold edge: chosen) and SoliBee.
   Click SoliBee, **Cancel**: still Rainbow Bee. Click SoliBee, **OK**: every face-down card
   is SoliBee, including in a new match. `/reload`: still SoliBee. Switch back to Rainbow Bee.
8. **Cards look like the Mac's:** every card is warm cream with a soft shadow under it. The
   numbers are solid bold (rounded, like the Mac's). Suits are smooth, with curved stems on
   the spade and club; the diamond is wider than before. Stars are a little bigger and sit
   inside the suit (3 fit across the diamond). Check the hearts in text (Rules, banners) and
   the little red favourite heart in Manage Decks still look right.

## F1. Review 2 fixes (overnight, 2026-11-25)

1. Finish a match, then close the result box with its **X**. Open **Manage Decks** from the
   toolbar and close it: the box stays closed.
2. Win a match with **Steal a Card** showing. Click **Change Deck**, then in Manage Decks press
   **Start Over** and confirm. Close Manage Decks: the box comes back with up-to-date words
   and buttons.
3. Finish a match with **No Stress Mode** on: no Change Deck. Turn No Stress off in Options:
   the box (open it again with a new match end, or reopen Options and OK) now shows Change Deck.
4. In Options, click **Crimson**, then the **+** square, and pick a colour: the gold ring moves
   to the + square (Custom is picked).
5. The "Rules:" box text is never cut short with "..." unless the rules are very long.

## F2. Games and picking up where you left off (feature 7)

1. Start a match and play two or three cards. Type `/reload`, then `/hcb`. The same match is
   there: same board, same hands, same rules and score. If it was the computer's turn, it
   carries on with its move.
2. Do the same, but `/reload` right after you placed a card (while cards are still flipping):
   the match comes back at the start of that turn.
3. Close the window with Escape while the computer is thinking: it waits. Open it again and
   it carries on.
4. Finish a match, `/reload`: no old match comes back (a finished match isn't kept).
5. Tabs for switching games appear once Solitaire and Beecell are in (features 8 and 9).

## F3. Solitaire (feature 8)

1. Open Honeycomb: tabs **Honeycomb** and **Solitaire** sit under the window. Click
   **Solitaire**: seven columns, the stock top left, four empty foundations top right.
2. Click the stock: three cards turn over (Draw Three). The status bar shows SCORE, MOVES and
   TIME, and the time counts up.
3. Click a face-up card, then a column it fits on (one lower, other colour): it moves. Drag a
   card or a run onto another column too. Double-click an Ace: it goes up.
4. Cards look like the Mac's: rank and small suit top left and upside down bottom right, pips
   in the middle, a big suit on Aces, a script letter on J/Q/K, cream with a shadow.
5. **Undo** takes back a move (in standard scoring it costs the points again). **Hint** rings
   a card to move (or the stock). **Restart** asks, then replays the same deal.
6. Switch to the Honeycomb tab and back: the Solitaire time didn't move while you were away.
   A Honeycomb match you left mid-way is still there too.
7. **Options** (Solitaire on screen): Draw One / Draw Three and Vegas Scoring Mode on the
   right. Change one mid-game and press OK: it asks "Start a new game?" first. Vegas: the
   status bar shows BANKROLL, starting at -$52.00; +$5 for each card up.
8. Play a few moves, `/reload`, `/hcb`: the same Solitaire deal is back.
9. **View Stats** in Options (Solitaire on screen) shows Klondike Statistics.
10. When every card is face up and the stock is empty, an **Autocomplete Game** box offers to
    finish; the **You Win!** box shows the score and time, with **Play Again**. With no moves
    left, **Game Over** offers New Game or Restart Game.
11. **J, Q and K sit like the Mac's** (2026-11-26). Find a J, a Q and a K, in Solitaire or
    Beecell (**New Game** until they show face up). Compare them with your Mac, or with the
    "after" picture Claude sent. The **Q's round part** is in the middle of the card and its
    tail sweeps down to the right. The **J** sits a little left of centre, and the **K** is
    centred. No letter is cut off at the edge.

## F4. Beecell (feature 9)

1. Click the **Beecell** tab: four free cells and four foundations on top, eight columns of
   face-up cards.
2. Click a card, then a free cell or a column it fits on. Drag runs too: how many cards a run
   can be depends on empty free cells and columns (try a long run with everything full: it
   won't move).
3. Double-click a card: it goes up if it can, otherwise to a free cell, otherwise a column.
4. Status bar: SCORE (+10 per card up, -15 to take one back), MOVES, TIME. **Undo**, **Hint**
   and **New Game** (asks first mid-game) work.
5. Switch tabs and back: Beecell's time waited; Solitaire and Honeycomb games are still there.
6. When every card can go up safely, a **Victory is guaranteed!** box offers Autocomplete.
   Stuck with no moves: **Game Over** with New Game / Restart Game.
7. `/reload` mid-game: the Beecell deal comes back. **View Stats** (Beecell on screen) shows
   Beecell Statistics.

## F5. Review 3 fixes (2026-11-26)

No test file needed for any of these.

1. **Hint starts from the best move.** Solitaire → New Game → press **Hint** and note the
   ringed card. Wait 3 seconds for the ring to fade, then press **Hint** again: the same card
   is ringed. Press **Hint** twice quickly: the second press rings a different move. Repeat in
   Beecell.
2. **No Stress leaves a paused game alone.** Solitaire → make a few moves → wait until the
   clock shows about 0:30. Click the **Honeycomb** tab → Options → tick **No Stress Mode** → OK.
   Options → untick it → OK. Click the **Solitaire** tab: the clock still shows about 0:30. Make
   a move: it counts up again.
3. **The computer waits on another tab.** Start a Honeycomb match. On the computer's turn,
   quickly click the **Solitaire** tab. `/reload`, then `/hcb` (it opens on Solitaire). Wait
   5 seconds, then click the **Honeycomb** tab: the computer starts its move now, not before.
4. **Both hint rings stay.** Solitaire → make a move (the clock starts) → press **Hint** until it
   shows a card going onto another card: both cards keep their gold ring for 2 seconds.
5. **Change Deck follows Options.** Finish a Honeycomb match with No Stress Mode off: the result
   box shows **Change Deck**. Options → tick **No Stress Mode** → OK: Change Deck goes away at
   once. Untick it → OK: it comes back.
6. **Dragging never sticks.** Solitaire → make a move so the clock runs. Drag a card and hold
   it for 3 seconds, then drop it on a pile it fits: it lands and the ghost card goes away.
   Drag another and drop it on empty felt: it goes back. Repeat in Beecell with a run of 3
   cards. Do this on both Forever and Retail.
7. **No moves left, like the Mac.** Solitaire with Vegas off, Draw One. When you've drawn
   through the stock with nothing to play, click the empty stock to recycle: no Game Over yet.
   Click the stock again to draw: now **Game Over** shows (if there's still nothing to play).
8. **Retail popups.** On Retail with Honeycomb loaded, start deleting an item and cancel, and
   change a key binding: no "action blocked by an addon" message.

## F6. Banners in Solitaire and Beecell (feature 12)

Options: Honey Mode on, Manually Dismiss Banners off, unless a step says otherwise.

1. **Welcome banner per game.** `/reload`, then `/hcb`. The game on screen shows a welcome
   banner (time of day, a holiday, or a plain hello) for about 3 seconds. Click the other
   two tabs: each shows its own welcome banner the first time, for about 2 seconds.
   Switching back to a tab you've already seen shows none.
2. **The banner looks like Honeycomb's**: the same dark box with gold text, in the middle
   of the table.
3. **A click only dismisses.** While a banner is up in Solitaire, click a card or the
   stock: the banner goes away and nothing else happens. Click again: now it acts.
4. **Idle nudge.** In Solitaire, make no move for a full minute: a banner nudges you. Then
   make a move and switch to Beecell for over a minute: coming back to Solitaire, no nudge
   straight away; it comes after another full minute there.
5. **A banner waits while away.** Make a banner show (step 1 after a `/reload`), and switch
   tabs or close the window straight away. Come back: the same banner shows again.
6. **Manually Dismiss Banners on** (Options): a banner stays until you click it or the board.
7. **Milestones** (hard to reach by hand; optional): your 10th, 100th and 1,000th win of
   Solitaire or Beecell shows a celebration banner, above the You Win! box.
8. **Honeycomb still has its own welcome.** `/reload`, open `/hcb` on the Solitaire tab,
   then click Honeycomb: Honeycomb's welcome shows then, not before.

## F7. The bee and vignette on Solitaire and Beecell (2026-11-26)

Background Felt Green, Felt Vignette on, Hide the Bee off.

1. **Solitaire:** a faint black bee and heart sits on the table, a little below the middle,
   behind the cards. The window's corners are softly darker (the vignette).
2. **Beecell:** the same bee in the same place, and the same dark corners.
3. **Honeycomb:** still its own bee behind the board, and only that one (no second bee).
4. **Hide the Bee** on (Options > OK): no bee on Solitaire or Beecell (or Honeycomb). Turn it
   off: the bee comes back.
5. **Felt Vignette** off: the dark corners go on every tab. Transparent background: no
   vignette, but the bee still shows, faintly, over the world.

## F8. Questions inside the window (2026-11-26)

Every "Are you sure?" question now shows inside Honeycomb's window, in a dark box with a
gold title, like the You Win! box. Nothing pops up at the top of the screen any more.

1. **Steal a card.** Win a Honeycomb match, choose a card to steal, and double-click it:
   "Are you sure you want to steal this card?" shows in the middle of the window. Click
   **Cancel**: nothing is stolen. Try again and click **OK**: the card is yours.
2. **The table is blocked.** While a question is up, click a card or button behind it:
   nothing happens until you answer.
3. **Escape is Cancel.** Open a question and press Escape: it closes as Cancel, and the
   window stays open. Walking keys (W, A, S, D) still move your character while it's up.
4. **Quit Match** mid-match asks inside the window.
5. **Solitaire:** New Game and Restart mid-game ask inside the window. In Options, switch
   Draw One / Draw Three mid-game and press OK: "Start a new game?" shows inside the window.
   Cancel keeps your game and the old setting.
6. **Beecell:** New Game mid-game asks inside the window.
7. **Reset Stats** (Honeycomb's Stats window, Solitaire's and Beecell's stats) asks inside
   that stats screen. **Start Over** (Manage Decks) asks inside Manage Decks.
8. **Switch tabs** while Solitaire's question is up: the question stays with Solitaire, and
   it's still there when you come back.

## F9. Pride background (2026-11-26)

1. Options > Background: a new **pink swatch** between Desert and the see-through one.
   Hover it: "Pride".
2. Click it, then OK: the table turns your pink (the same as your Custom pink). It stays
   after `/reload`.
3. (Optional) With WoW in Spanish, its name is "Orgullo".
4. **The colour's name doesn't clip.** Open Options on the **Solitaire** tab. Click each
   swatch: its name (for example "Royal Blue", "Custom Felt Color") shows on its own line
   under the swatches, and never runs into Draw Mode on the right. The eighth swatch (+)
   stays clear of Draw Mode too. Felt Vignette and View Stats sit just below the name.

## F10. Window zoom (feature 11, 2026-11-26)

1. `/reload`, then `/honeycomb`. The window opens in the middle at its usual size. A small
   **grip** (three little diagonal lines) sits in its bottom-right corner.
2. **Drag the grip out** slowly. The whole window grows (cards, words, buttons, felt), the
   top-left corner stays put, and a small **percentage** (like "120%") shows by the grip.
   Let go: the percentage goes away.
3. **Limits:** keep dragging out. It stops at **250%** (or sooner, if 250% wouldn't fit your
   screen). Drag back in: it stops at **50%**. Words stay sharp at every size.
4. **Play a little at a bigger size:** in Honeycomb, drag a card onto the board; in
   Solitaire and Beecell, drag a card or a stack. The card under your cursor is the same
   size as the cards on the table, and drops where you let go.
5. **Side windows:** open Manage Decks, then View Stats (Options > View Stats). Both are
   zoomed like the main window (Manage Decks is big, so it stops growing when it would go
   off your screen).
6. **Remembered:** drag the window somewhere else, then `/reload` and `/honeycomb`. It opens
   in the same place at the same size.
7. **Reset Size:** Options > **Reset Size** (next to View Stats). Straight away (no OK
   needed), the window goes back to normal size in the middle of the screen. Options stays
   open; press Cancel or OK to close it.
8. **Combat mid-drag:** start dragging the grip and get into combat (or press Escape). The
   window hides; when it comes back, nothing is stuck to your mouse.
9. (Optional) With WoW in Spanish, the button says "Restablecer Tamaño".

## F11. Vulpera and Moogle card backs (feature 13, 2026-11-26)

1. `/reload`, then `/honeycomb` and Options. Under **Card Back:** there are now **four**
   little cards in one row: Rainbow Bee, SoliBee, Vulpera, Moogle. The chosen one has the
   gold outline and its name shows on the line underneath.
2. Hover each one: its name pops up.
3. Click **Vulpera**: the gold outline moves and the name underneath says "Vulpera".
   Press **Cancel**: your cards keep their old back.
4. Open Options again, click **Vulpera**, then **OK**. Every card back (your hand, the
   opponent's hand, and Solitaire's face-down cards and stock) shows the Vulpera.
5. Do the same with **Moogle**. The Moogle is black lines on the cream card (no white box
   around it).
6. `/reload`: the back you picked is still there.
7. **Look check:** at normal size, do the Moogle's thin lines read well enough on a small
   card? (If they're too faint, I can draw them thicker.)
8. **Nothing clips:** on the **Solitaire** tab, open Options. The four backs and the name
   line sit clear of Draw Mode below them.
9. (Optional) With WoW in Spanish, the names stay "Vulpera" and "Moogle".

## F12. Code review leftovers (2026-11-27)

1. **Tab switch closes boxes.** On Solitaire, open Options, then click the Beecell tab:
   Options closes. Open Beecell's Statistics (Options > View Stats), click the Solitaire
   tab: the Statistics box closes too.
2. **Idle banner waits on return.** Start a Honeycomb match and, on your turn, wait about
   40 seconds. Click the Solitaire tab, wait about 40 seconds, then go back to Honeycomb.
   No "no move for a minute" banner straight away; it comes about a minute after you came
   back.
3. **Clock after `/reload`.** In Solitaire, make a move so the clock runs, then `/reload`
   and `/honeycomb`. The clock keeps counting without you moving. Same in Beecell.
4. **+10 popup.** In Solitaire (Honey Mode on), send a card up that has a face-down card
   under it. The popup says **+10** (before it said +15). The score still goes up 15.
5. **Autocomplete.** Play a Solitaire deal until the box offers autocomplete. Its title says
   **"Victory is guaranteed!"**. Press Autocomplete Game, then press Undo while cards are
   still flying up: every card comes back down at once, not just one.
6. **Hints.** In both games, press Hint a few times during a deal. The first hint should
   be a sensible move (for example turning over a hidden card rather than a risky move
   up). Make a move, then press Hint: it never suggests moving that card straight back.
7. **Tabs** still show under the window with their names on both Forever and Retail.

## F13. A drag goes through a banner (2026-11-27)

1. In **Beecell**, press Hint twice (or wait for any banner). While the banner shows, drag
   a card: the banner closes and the card comes with you in the same drag.
2. A plain click while a banner shows still only closes the banner.
3. Same in **Solitaire**.
4. Dragging feels like before (no wobble).

## F14. Creature card backs (feature 14, 2026-11-27)

Do this on **both Forever and Retail**.
1. `/reload`, then open Options. Under **Card Back:** there's now a **dropdown** with a
   **preview card** beside it (the row of little cards is gone).
2. Open the dropdown: Rainbow Bee, SoliBee, Vulpera, Moogle, then the 18 creatures (Murloc
   through Panda Cub, Prairie Dog, and Bee on Retail or Silithid Wasp on Forever). A long list scrolls.
3. **Check every creature:** pick each one and look at the preview card. Note any that show
   **nothing**, the **wrong creature**, or look **too small / cut off**. Send me the list
   for each client and I'll swap their numbers.
4. Pick one, press **OK**: every face-down card you can fully see (Honeycomb hands and
   board, Solitaire's stock) shows it on a plain cream card. Cancel instead keeps your old
   back.
5. Turning a card over shows Rainbow Bee for the split second of the flip, then the face.
   Solitaire's face-down column cards show Rainbow Bee strips.
6. Pick a picture back again (e.g. Rainbow Bee) and OK: all creatures go away.
7. (Optional) With WoW in Spanish, the creature names are WoW's Spanish ones (Múrloc,
   Lechúcico, Diablillo...). Please check them.

## F15. WoW pictures as card backs (feature 16, 2026-11-27)

1. `/reload`, open Options, open the **Card Back** dropdown. After Rainbow Bee, SoliBee,
   Vulpera and Moogle come 11 new ones: 9 **class crests** (Warrior to Druid) and
   **Alliance** and **Horde**; then the creatures. (The Darkmoon cards were dropped.)
2. Pick each new one and look at the preview card: a WoW picture in the middle of the
   cream card. Note any that show **nothing**, look **blurry**, or are **cut off / badly
   placed** (the faction crests are the likeliest to need a nudge).
3. Pick one, press OK: every face-down card shows it (in Solitaire too, including the
   partly covered column cards). It stays on through a card flip.
4. (Optional) In Spanish: "Emblema de Mago", "Alianza"... please check.

## F16. Options in two tabs, Card Font, Pictures, Auto-Open/Close, minimap (feature 17, 2026-11-27)

1. `/reload`, open Options. Two tabs at the top: **Look** and **Settings**. Nothing overlaps
   or runs off the edge on either tab (in English, and Spanish if you check it).
2. **Look tab:** Background swatches, then **Picture:** (a dropdown with a small preview),
   Felt Vignette, Hide the Bee on the left; Card Back (dropdown + card) and **Card Font:**
   (dropdown + "A 7 10 K" sample) on the right.
3. **Pictures:** pick each one (Marble, Rock, Parchment, the nine class backdrops) and OK.
   Note any that show nothing, look stretched or blurry. None goes back to your colour.
4. **Card Font:** pick Morpheus, OK. Honeycomb's card numbers change; in Solitaire and
   Beecell the corners become text in that font (both corners upright: WoW can't turn
   text). Try each font (Honeycomb Bold, Friz Quadrata, Morpheus, Arial Narrow).
5. **Settings tab:** your checkboxes, Show Minimap Button, View Stats and Reset Size on the
   left (Solitaire's Draw Mode and Vegas below them when Solitaire is on screen); Auto-Open
   and Auto-Close on the right. Unticking a main switch greys its choices.
6. **Auto-Open / Auto-Close:** tick At Campfire, make a campfire (Basic Campfire) and stand
   by it: the game opens. Tick In Sleeping Bag, unroll your sleeping bag: it opens. (Leaving
   Campfire and Leaving Sleeping Bag were removed on 2026-11-28, see F21.) Tick
   After Flight Ends and take a flight: it opens on take-off, closes on landing. Untick
   Entering Combat and fight something: the game stays open.
7. **Minimap button:** on by default (since 2026-12-12): a bee button on the minimap's edge.
   Click it to open and close; drag it round the edge; `/reload` keeps its place. Untick
   Show Minimap Button to hide it; after another `/reload` it stays hidden.

## F17. Coloured windows, new defaults, Transparent and Pink (2026-11-27)

1. `/reload`. The table shows **Warrior: Arms** and card numbers are in **Friz Quadrata**
   (Solitaire corners as text), without touching Options.
2. Options > Look > Card Back: pick a **class crest**. The preview (and, after OK, every back)
   shows the cream edge, a thin gold line and a window in the **class colour** with the crest
   in it. Try Alliance (blue) and Horde (red).
3. Pick a **creature**: it stands in a **nearly black** window. When a card flips, the empty dark
   window shows for a moment; Solitaire's face-down column strips show it too.
4. Swatches: six now (Felt Green, Crimson, Royal Blue, Charcoal, Desert, **Pink**) plus Custom.
   Hover the pink one: "Pink".
5. **Wide creatures:** pick the Dragon Whelp, Onyxia, the Gryphon, the Harpy, the Raptor, the
   Kodo and Ragnaros in turn. Each fits inside its window, wings and tails included. If one
   is now too small or still pokes out, tell me which.
6. **J/Q/K letters:** with Friz Quadrata (or any font but Honeycomb Bold), Solitaire and
   Beecell's Jacks, Queens and Kings show that font's own big capital J, Q, K in the middle
   instead of the script letters. **Arial Narrow** keeps the script letters (its corners are
   still Arial Narrow). Honeycomb Bold brings the picture corners back too. Skurri is gone
   from the Card Font list.
7. Picture list: **None, Transparent**, then the pictures. Transparent shows a checkerboard
   preview; after OK the world shows behind the cards and Felt Vignette greys out.

## F18. Honeycomb Help (feature 18, 2026-11-27)

1. `/reload`, `/honeycomb`, Honeycomb tab: a small **?** sits just left of the window's X.
   Hover it: "Honeycomb Help".
2. Click it: **Honeycomb Help** covers the board: a subtitle, then Overview & Objective,
   Core Gameplay & Mechanics, Match Modifiers & Special Rules (all 13 rules), Card Bank &
   Stealing, No Stress Mode, and In World of Warcraft. No odd boxes where emoji were, and the
   ★ in "5★" shows properly.
3. Scroll with the mouse wheel or drag the bar on the right; it stops at the top and bottom.
4. **Done** closes it; so does clicking the ? again.
5. Switch to Solitaire or Beecell: the ? goes away. Back on Honeycomb, it's there again.
6. (Optional) In Spanish: "Ayuda de Honeycomb" and the Spanish text; please check the
   WoW section ("En World of Warcraft"), written by hand.

## F19. Prairie Dog card back (feature 14, 2026-11-28)

1. `make install`, then `/reload` on Forever.
2. Open Options, **Look** tab, open the **Card Back** dropdown and scroll to the end:
   **Prairie Dog** is between Panda Cub and Silithid Wasp.
3. Pick it and look at the **preview card**: a little prairie dog stands in the dark
   window, moving. Tell me if it shows **nothing**, the **wrong creature**, or looks
   **too close / cut off** (I'll pull the camera back).
4. Press **OK**: Honeycomb's face-down cards and Solitaire's stock show the prairie dog.
5. (Optional) In Spanish, its name is "Perro de pradera". Please check it.

## F20. Pop up when you die (feature 19, 2026-11-28)

Best done somewhere low level and safe (for example killing yourself on a high-level mob
near a graveyard), with no other addons that move WoW's pop-ups.
1. `make install`, then `/reload` on Forever. Open Options > **Settings**: under
   Auto-Open there's a new **When Dead**, and under Auto-Close a new **When Alive Again**.
   Both are **unticked**. Turning off a group's main switch greys them like the others.
2. With both still off, close Honeycomb and die: **nothing opens**. Release and run back.
3. Tick **When Dead**, press OK, close the window, and die. **Honeycomb opens** on the game
   you played last. WoW's **Release Spirit** box shows **above** the window, and clicking it
   works.
4. Release and run back as a ghost: the window **stays open**. At your corpse, WoW's
   **Resurrect** box shows above the window and works. Back alive, the window **stays
   open** (When Alive Again is still off).
5. Tick **When Alive Again** too, press OK. Die (it opens), release, run back and resurrect:
   it **closes** as you come back to life.
6. (If you can) Die again and take the **spirit healer's** resurrection: its **Accept** box
   shows above the window, and the window closes as you come back. Or have a friend
   resurrect you before releasing: the **Accept** box shows above, and it closes.
7. Die **in combat** (with Auto-Close > Entering Combat on): the window opens as soon as
   you're dead, with **no** "opens after combat" message in chat.
8. `/reload` while you're a ghost: the window **doesn't** pop up by itself (it only opens
   at the moment you die).
8a. **Playing when you die** (code review fix, 2026-11-28): untick Auto-Close > **Entering
   Combat**, press OK, open Honeycomb and keep it open. Die outside combat (jumping off a
   high cliff is easiest). WoW closes its windows as you die, but Honeycomb **is open**
   once you're dead (it may blink). Tick Entering Combat again afterwards.
8b. **Spirit healer and Return to Graveyard** (these sit on a lower layer than Honeycomb):
   as a ghost with the window open, talk to the spirit healer. Can you see and click its
   talk window and "Return me to life"? If WoW shows a **Return to Graveyard** button,
   is it covered? Tell me either way; moving the window aside is fine as an answer.
8c. (Only if you have a Holy priest with **Spirit of Redemption**) Die in a fight: tell me
   whether Honeycomb opens **while you're the spirit** (still healing) or only afterwards.
9. Honeycomb's **?** Help, In World of Warcraft: the Auto-Open line now mentions dying and
   coming back to life.
10. (Optional) In Spanish: "Al morir" and "Al revivir", and the Help line. Please check them.

## F21. The newer camp campfire, and no more Leaving Campfire / Sleeping Bag (2026-11-28)

1. `make install`, then `/reload` on Forever. Options > Settings: under Auto-Close,
   **Leaving Campfire** and **Leaving Sleeping Bag are gone** (After Flight Ends, When
   Alive Again and Entering Combat are left).
2. Tick Auto-Open > **At Campfire**, press OK, and close the window.
3. Go to the camp campfire and sit by it (until **Welcoming Campfire** shows): Honeycomb
   **opens**. (Tell me if it opens as soon as you walk up instead, or only once you sit.)
4. Close the window yourself while still by the fire: it **doesn't** pop open again.
5. Walk well away (Campfire Nearby still shows in your buffs): **nothing happens**, the
   window stays as it is.
6. Come back to the fire and sit again: it **opens again**.
7. An ordinary campfire (Cozy Fire) still opens it; walking away leaves it open.
8. Tick **In Sleeping Bag**, unroll your bag: it opens; walk off: it **stays open**.
9. (2026-12-02, campfire refresh) Close the window by hand and **stay by the fire for 3 or 4
   minutes**, through several refreshes of the buff: it stays **closed** every time. Then walk
   well away until the buff is gone (about 10 seconds), come back: it opens **once**.

## F22. Draw Poker (Video Poker, feature 15, 2026-11-28)

No file or picture needed. Jacks or Better wins about half the hands, so a few deals show
both a win and a loss.

1. `make install`, then `/reload` on Forever and `/hcb`. A fourth tab, **Draw Poker**, sits
   after Beecell. Click it: a loading banner, five face-down cards, a **Deal** button, and
   the faint bee and vignette on the table.
2. Click **Deal**: the cards deal one by one, and the buttons change to **Hold All**,
   **Clear** and **Draw**.
3. Click two cards: each **lifts up**. Click one again: it drops. **Hold All** lifts all
   five; **Clear** drops them all.
4. Hold any pair (or high cards) and click **Draw**: held cards stay, the others change. A
   second later the table darkens and a box names the hand, like **"Jacks or Better!"**, or
   says **"Not today, partner!"**. Play until you've seen both.
5. Win two in a row: the box adds **"2 wins in a row!"**.
6. Leave the box: after about five seconds it goes and the cards turn face down. Next time,
   click the box straight away: it deals the next hand.
7. Between hands, Options > Settings > Variant: pick **Deuces Wild**, OK (no question).
   Deal and play a few: a pair alone is "Not today, partner!", Three of a Kind wins, and
   every 2 is wild (hold your 2s).
8. Pick **Bonus Poker** the same way and play a few: a pair of Jacks or better wins again.
9. Deal, then Options, pick **Jacks or Better**, OK: it asks **"Start a new game?"**.
   Cancel: the hand is still there and the type hasn't changed. Do it again and click
   **New Game**: the hand goes, the cards are face down, and Jacks or Better is picked.
10. **Tabs mid-hand:** Deal, hold two cards, click the Solitaire tab, then Draw Poker
    again: the same five cards, the same two held.
11. **/reload mid-hand:** Deal, hold two cards, `/reload`, `/hcb`: the same hand comes back
    with the same two held, and Draw works.
12. `/reload` while the result box shows: it comes back with face-down cards, ready to Deal.
13. **Banners:** wait a full minute on Draw Poker without clicking: an idle banner. While
    a banner shows, clicking a card only dismisses it.
14. Options > **View Stats**: "Draw Poker Statistics" with Hands Played, Hands Won, Win
    Rate, Cur. Streak, Best Streak and Royal Flushes, and no credits or bets. Reset Stats
    asks first.
15. **Shared look:** change the card back, Card Font or Hide the Bee in Options > Look:
    Draw Poker's cards and bee follow. Zoom with the corner grip; combat hides the window,
    a flight pops it up.

## F23. Video Blackjack (Blackjack, feature 15, 2026-11-28)

No file or picture needed. Blackjacks and splits come up by chance, so steps 6 and 7 may
take a few hands; keep dealing until you see them.

1. `make install`, then `/reload` on Forever and `/hcb`. A fifth tab, **Video Blackjack**,
   sits after Draw Poker. Click it: a loading banner, two face-down cards for the dealer
   and two for you, a **Deal** button, and the faint bee and vignette on the table.
2. Click **Deal**: the cards fade in one by one. The dealer's second card stays face down.
   **DEALER** shows the total of the face-up card only; **PLAYER** shows your total.
3. The buttons are **Hit** and **Stand**, plus **Double** when your two cards make 9, 10
   or 11, and **Split** when they're the same rank (two 8s, two Kings).
4. Click **Hit** until you pass 21: the hand ends by itself, the dealer's card turns
   over, and a second later the table darkens and the box says **"Bust!"** with both
   totals ("Dealer: 17", "Player: 24"). The dealer didn't draw any cards.
5. Deal again and **Stand** on a good total: the dealer draws until 17 or more, then the
   box says **"You Win!"**, **"Push"** (same total) or **"Not today, partner!"**. Win two
   in a row: the box adds **"2 wins in a row!"**.
6. **Blackjack:** when you're dealt an Ace and a 10, J, Q or K, Hit and Stand go grey, and
   after a moment the box says **"Blackjack!"**. If the dealer gets one instead, Hit and
   Stand go grey and a second later the hand ends.
7. **Split:** with two of a kind, click **Split**: two hands side by side, the first one
   outlined in yellow, and PLAYER shows both totals ("11 / 18"). Finish the first hand:
   the outline moves to the second. Split Aces get one card each and finish by
   themselves.
8. **Double:** on 9, 10 or 11 click **Double**: exactly one more card, then the dealer
   plays.
9. Leave the box: after about five seconds it goes and the cards turn face down. Next
   time, click the box (or the cards) straight away: it deals the next hand.
10. **Tabs mid-hand:** Deal, Hit once, click the Draw Poker tab, then Video Blackjack
    again: the same cards, still your turn.
11. **/reload mid-hand:** Deal, `/reload`, `/hcb`: the same hand comes back with the
    dealer's card still face down, and Hit and Stand work. Try it after a Split too.
12. `/reload` while the result box shows: it comes back with face-down cards, ready to Deal.
13. **Banners:** wait a full minute on Video Blackjack without clicking: an idle banner.
    While a banner shows, clicking a card only dismisses it.
14. Options: no Blackjack settings of its own. **View Stats**: "Blackjack Statistics"
    with Hands Played, Hands Won, Hands Lost, Pushes, Blackjacks, Win Rate, Cur. Streak
    and Best Streak, and no credits or bets. Reset Stats asks first.
15. **Shared look:** change the card back, Card Font or Hide the Bee in Options > Look:
    Blackjack's cards and bee follow. Zoom with the corner grip; combat hides the window,
    a flight pops it up. All five tabs fit along the bottom of the window.

## F24. Themes and Settings tabs; Options only for variants (2026-11-28)

1. Open Honeycomb. Under the window, after the games' tabs, there are two more: **Themes**
   and **Settings**.
2. Click **Themes**: Background, Picture, Felt Vignette, Hide the Bee, Card Back and Card
   Font. Pick another background colour and card back: they change straight away. There's no
   OK or Cancel.
3. Click **Settings**: the check boxes, Reset Size, and Auto-Open / Auto-Close (no View
   Stats). Untick Sound Effects, go to Solitaire and move a card: no sound. Tick it again.
4. **View Stats is on each game's toolbar:** Honeycomb (after Manage Decks), Solitaire
   (after Options), Beecell (after New Game), Video Poker (after Options) and Blackjack
   (bottom left). Each shows that game's Statistics. In Spanish, "Ver Estadísticas" fits
   its button.
5. Close the window and type /honeycomb: it opens on the game you played last, not on Themes
   or Settings.
6. **Solitaire:** click Options. A small box shows only Draw Mode and Vegas Scoring. Change
   one and press OK: it's used. Open it again and press Cancel: nothing changes.
7. **Video Poker:** Options shows only its game choice.
8. **Honeycomb, Beecell and Blackjack:** no Options button.
9. (Optional, Spanish) the tabs say **Temas** and **Ajustes**.
10. **Centred toolbars:** in every game the buttons along the bottom sit in one row in the
    middle. Tick Hide Hint Button: Solitaire's and Beecell's rows close up and stay centred.
11. **Class crest backs:** pick a class crest (e.g. Mage) on Themes. Its window is black in
    the middle with the class colour glowing round the edges. Alliance and Horde keep the
    light middle.
12. **Help wording:** open Honeycomb's ? Help. No Stress Mode says "on the Settings tab", and
    the WoW section says the sleeping bag is "Forever only".
13. **Retail:** on Settings, Auto-Open has no In Sleeping Bag; Forever still has it.

## F20. Help for every game (feature 20, 2026-11-29)

1. Run `make install` in `wow/`, then `/reload` in game.
2. On **Solitaire**, click the **?** by the close button: "Klondike Solitaire Help" covers the
   game. Scroll to the bottom: Overview, Setup, Rules, Strategy, No Stress Mode, In World of
   Warcraft. **Done** closes it.
3. Do the same on **Beecell** ("Beecell Help"), **Draw Poker** and **Video Blackjack** (these
   two have no No Stress Mode section and no betting words).
4. With Help open, click another tab: Help closes. Click **?** again: that game's guide.
5. **Themes** and **Settings** have no **?**. Honeycomb's Help is as before.
6. Open **View Stats**, then **?**: Help covers the statistics; Done shows them again.
7. (Optional) In Spanish, read the guides and check the wording.

## F25. Custom Card Colors and the Themes preview (feature 21, 2026-12-01)

No test file needed: everything is on the Themes tab.

1. Run `make install` in `wow/`, then `/reload` on Forever.
2. Before you change anything, play a few moves of Honeycomb and Solitaire. The cards look
   just like before: cream, a thin dark edge, the same backs. Check a creature back (for
   example Murloc) and a class crest too: their cream edge and gold line look the same.
3. Open the **Themes** tab. Across the top is one wide preview of the table: your background
   (or picture), the faint bee in the middle, a black Ace and a red 7 on the left, a
   face-down card with a gold ring and a Honeycomb card on the right. The old small picture
   preview, card-back card and "A 7 10 K" sample are gone.
4. Change the **Picture**, untick **Felt Vignette**, tick **Hide the Bee**, change the
   **Card Back** and the **Card Font**. Each one shows in the preview straight away. Put
   them back how you like them.
5. Under Card Font is **Card Colors:** with five swatches: Card Background, Card Outline,
   Black Suit Text, Red Suit Text, Hint Highlight. Check the last row isn't cut off at the
   bottom of the window.
6. Click **Card Background** and pick a pink in WoW's colour picker. The preview cards turn
   pink as you drag. Press **Okay**. Click **Cancel** on another try: the colour goes back.
7. Try the other four colours. The edges, the black and red suits, and the gold ring each
   change in the preview.
8. Go to **Honeycomb** and start a match. Your cards' numbers use Black Suit Text and the
   opponent's use Red Suit Text, and every card body is your Card Background, face down too.
   Use **Hint**: its ring is your Hint Highlight. If you win, the cards you can steal still
   have a **yellow** border (like the Mac).
9. Go to **Solitaire**, **Beecell**, **Poker** and **Blackjack**: the cards use your colours.
   Use Hint in Solitaire and Beecell: the rings are your Hint Highlight.
10. Pick **Moogle**, **Rainbow Bee** and a **class crest** as the Card Back: the card behind
    each one is your Card Background colour.
11. Back on Themes, click **Reset**. It asks "Reset Card Colors". **Cancel** keeps your
    colours; **Reset** puts every card back to cream.
12. `/reload`: your colours (or the reset) are still there.
13. Retail: steps 3, 6, 8 and 11.
14. (Optional) In Spanish: "Colores de Carta:", the five names and the Reset question.
15. (Code review 7) Click **Card Background**, and with the picker still open click **Reset**,
    then **Reset** in the question. The picker closes and the cards stay cream.
16. (Code review 7) `/reload`, open **Themes** first, and pick **Murloc** as the Card Back. He is
    the same size, for the size of the card, as on Solitaire's face-down deck. (A claw may
    poke out a little.)
17. (Code review 7) Pick **Moogle**, **SoliBee** and **Vulpera**: the lines look as solid as
    before, with no grey edge round the art.

## G. WoW life

1. With the window open, attack something: the window disappears. When combat ends it comes back.
2. Close the window, start combat, type `/honeycomb`: chat says it'll open when combat
   ends, and it does.
3. Take a flight path: the window pops up as you take off.

## H. Spanish (optional)

1. In the Battle.net launcher, set WoW's game language to Español and restart the game.
2. Open Honeycomb: buttons, rules, banners and messages are in Spanish.
3. Set the language back to English afterwards.
