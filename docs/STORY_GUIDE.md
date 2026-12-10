# Story and tone guide

Read this before writing any story, season, cast, bark or flavour text. It collects Matt's notes from the
December 2026 playtests. Where it disagrees with an older doc, this guide wins. The voice rules in
[GAME_DESIGN.md](GAME_DESIGN.md) §6 still apply.

## Tone
- **Keep the "it's a show" commentary low.** The game is set on a game show, but the writing shouldn't keep
  saying so. Lines about ratings, cameras, viewers, episodes, the edit or ad breaks should be rare seasoning,
  not the joke in every line. Example of what to avoid: a finisher callout that reads "RATINGS GOLD!".
- **Stories are played straight.** Each show's storyline is a normal, silly or satirical take on its TV format
  (a reality competition, a gothic mystery, a game show, a nature documentary). It is not a story about making
  the show. Characters and documents never refer to themselves as performers, scenes, takes or episodes.
- **The one exception is Velocorp season 1** (*Hostile Takeover*). Its meta premise (Velocorp buying the dungeon
  it films in) is allowed. Don't add more meta seasons.
- **The central thread is played straight too** (the campaign, *Last Call*, [CAMPAIGN.md](CAMPAIGN.md)): a real adventure
  in Marrowfield, the county above the Dungeon, with real places and people. It never refers to the shows, series,
  seasons or the game's own loops.
- **Silly beats self-aware.** Make the in-world situation funny (a curse that comes with a gravy boat) instead of
  winking at the audience ("one last performance").
- Satire punches at systems, corporations and media, never at real groups of people.

## Voices
- **The System AI** runs the dungeon. It is sarcastic, bureaucratic and indifferent to the show. It writes world
  text, item descriptions, achievements and tips.
- **The show-runner** (Chad for Velocorp, Viktor Gravemark for Gravemark) tells the story and cheers you on. Even
  the show-runner should talk mostly about the action and the plot, and only now and then about the show.
- **Story documents** (the prop found on each floor) are written by the characters inside the story. They never
  mention the show, the contestant as a contestant, cameras or audiences.

## Story structure
- **Show logic must make sense.** Velocorp is the production company, so nothing can take Velocorp over. Ask
  who owns what and who wants what before writing a conflict.
- **Exposition.** Every season has a short `blurb` (the logline) and a `premise` of two or three sentences. The
  premise says who everyone is, what they want and why you're there. Never leave a name unexplained; the note
  that started this rule was "What is Paragon?".
- **The cast.** Every cast member has:
  - a `role` that says who they are to the story, e.g. "Dungeon Management: Head Office"
  - a `line` that explains them, not just a joke
  - a portrait that fits their character (an enemy `sprite`, or a code-drawn `look`). Example: Chad should look
    like a corporate bro.
  "You" is the player's own sprite.
- **The story follows the levels.** Each chapter names its `set` (the biome of that floor) and an `objective`
  in plain words ("Infiltrate the Sewers and find..."). The validator checks the sets against the floor order.
  The narrative must explain the route, for example why you start in the Sewers and climb to the head office.
  Floors are split evenly between an org's sets, so check which floor is on which set before writing.
- **One beat per floor.** When a floor starts, the show-runner advances the plot once: the chapter's intro
  plus its goal. Finding the floor's story prop plays the reaction and teases the next floor (the
  `cliffhanger`). Don't add extra recaps or banners on top.
- **Boss and finale.** The last chapter sets up the season's boss, and the `finale` line pays the story off
  when the boss dies.
- **Every boss is in the story.** Each set ends with its boss, so a mid-season boss (Hollowmere's Curator on
  floor 3) needs a reason to be there in that chapter, and its fall gets a short `boss_dialogue` (only on a
  mid-season boss floor; the validator checks). Matt's Deck note (2026-12-10) "story telling is unclear" came
  from a season whose bosses contradicted it: the Curator died on floor 3 and the next floors talked about
  him winding down. Check the sets' `boss` before writing, and close every named thread in the finale.

## Dialogue (the plot beats)
Matt's note (2026-12-08): the story read as one long voice line on the ON AIR banner, and it wasn't snarky
enough. Plot beats now **stop the action** and play in a dialogue box: the speaker pops up with a portrait,
their name and a speech bubble, and the player presses to continue (`StoryDialogue`). Three moments do this:
the floor start (`dialogue`), finding the floor's story prop (`found_dialogue`) and the boss falling on the
last floor (`finale_dialogue`).
- **An exchange, not a monologue.** Two to four lines (five at most), each one or two sentences, 200 characters
  max. The host (the show-runner) sets the scene; someone else answers back. Don't make the player read a
  speech.
- **Snarky and in character.** Every line should have a joke or a jab in it, in the speaker's own voice:
  - Chad: loud, upbeat, says "champ", never reads anything, takes credit.
  - Viktor Gravemark: hushed, pretentious, finds everything profound.
  - The villains talk back: the Regional Manager is petty, the VP of Synergy is smug, Lady Hollowmere is
    imperious and very cross about being alive.
  - The System AI butts in to deflate whoever just spoke: dry, bureaucratic, insulting. Any season can use it
    without adding it to the cast.
- **Speakers come from the cast.** `speaker` is a cast `name` (or "The System AI"), so the dialogue box can
  show their portrait. The season's `host` is the show-runner's cast name; the host stands on the left and
  everyone else on the right. The validator checks every speaker and line length.
- **The beat still moves the plot once.** The floor exchange says where you are and why; the GOAL (the
  chapter's `objective`) shows above it, so lines don't need to repeat it. The found exchange reacts to the
  document and ends with the tease of the next floor.
- Keep `intro`, `found` and `cliffhanger` too: they are the same beats as one line, used on the ON AIR banner
  in bot and smoke runs (which never stop for dialogue) and as fallbacks.

## Seasons and reruns
- Seasons are persistent per show. Winning season N opens season N+1.
- A new season means a new story, or the next part of the existing one. It is never the same story renumbered.
- A won season can air again as a rerun. It is labelled "Season 1: Title (Rerun 2)" and never "Season 2".
  Reruns tell the same story, harder and better paid (more XP, Residuals and Fame).
- Players pick the season and the rerun separately, at the Stage Door and on the title screen.

## Checklist for a content run
1. Read this guide and the show's entry in GAME_DESIGN §3 (what the show satirises).
2. Write the `premise`, the cast with roles, lines and portraits, then one chapter per floor. Each chapter has
   its `set`, `objective`, `intro`, a prop document, `found`, and a `cliffhanger` on every floor but the last.
   Then write the `dialogue` and `found_dialogue` exchanges for every chapter and the `finale_dialogue`.
3. Reread every line against the Tone section. Cut show self-reference, especially in documents.
4. Run `dev.gd -- test` (`test_story.gd` validates sets, objectives, portraits and the cast). Then look at
   the premiere (`--premiere`), the dialogue box (`--dialogue`) and the Quests and Cast tabs (`--open=show_quests` / `show_cast`).
