# Parts checklist

What a full stage-maker toolbox needs, and where this game stands. Every part here is our own design and name.

## In the game (v1.3)
- Terrain: ground, steep slope, gentle slope, hard block, brick, spark box (coin / growth / ember / frost / glide / shield inside), ice block, power block, on/off switch, switch blocks (red / blue), blink blocks (two sets), hidden block, cloud block, falling block, spike block, bounce block, conveyor, burner
- Items: coin, frozen coin, growth, ember, frost, glide and shield canisters, suit keys (heart, spade, diamond, club)
- Hero moves: run, jump, twirl (safe on spikes), wall jump, ground pound, bouncing shot (tap), straight shot (hold, then let go), ladder climb, glide
- Enemies: Grub, Bramble (spiked), Scrap bot (rebuilds), Iron cap (fireproof), Shellback (kick the shell), Flit (flyer), Shade (moves when your back is turned), Snapper (biting plant), Lobber (thrower). Walkers can be big, winged, or stacked on each other.
- Bosses: five boss types on two rigged mech bodies: black-gold (Stalker, Gunner, Flyer) and blue-gold (Charger, Jumper), 3 stomps each
- Aurora (from My Echo Vision, on her free brain) is on the web page as guide, tutorial and troubleshooter: she reads the screen aloud, explains buttons and parts, lights up the next button, and in test builds makes a problem report with the stage in it. Her link is scripts/aurora_link.gd and docs/guide.js; set TEST to false in guide.js for launch
- Bigger text everywhere, with wider buttons to hold it
- Wall panel: a thin flat solid-colour wall (eight colours, Type changes it) for rooms and hallways; panels join up and close their corners
- Beat it before you share it: Share runs a clear check, from the Start and from every checkpoint flag, one life each; any change to the stage means beating it again
- Limits on screen: parts, enemies and board size in the top bar, and the full limits in Stage rules
- The building backdrop is a calm blue for every theme (the theme shows on the blocks and in play)
- Share stage: the menu makes a link (or a code) that holds the whole stage; opening the link or using Enter code loads it. No server or account. Codes are checked on load: unknown parts and anything outside the two worlds are dropped
- Saves and codes now keep water, hero, music and the Under world theme
- Hero sounds: sword slash, blaster pellet, big charged blast, bomb (63 sounds)
- Title screen: a playground you run around in, with MAKE, PLAY and AUTO; Home in the menu returns to it
- Seven ready-made stages under PLAY (the hand-built Meadow Climb plus six auto builds picked and checked start-to-goal, each with its own hero, theme, music and an Under world bonus room)
- Friendlier interface: cream rounded buttons on blue panels, a Menu for Home, Auto build, Stage rules, New, Save and Load
- Auto builds leave landing room after a jump before the next drop; the seesaw plank sits half a block high
- Two worlds per stage: Main and Under (World button in the editor), each 48 x 16 x 32 blocks with its own 3000-part count and its own theme; rift gates of the same colour link them, six colours
- Heroes: Noct (dark, long sword and cape: combo, second jump, backdash, hold Jump after the second jump to fly as a bat), Veil (white, sword that takes the power of what it cuts down, second jump, backdash) and Nova (orange, arm cannon: running jumps spin and knock out enemies, hold Pound to roll as a ball, Fire in the ball lays a bomb)
- Heroes: Bolt (blue, arm cannon: tap for pellets, hold and release for a charged blast, crouch + jump while running is a dash) and Blade (red, energy sword: three-stroke combo, mid-air second jump, dash). Both use the shared rigged model and the same motion clips
- Heroes (pick in Rules): Runner, and Puff - a round floater: Jump in the air flaps up to six times and drifts down, hold Fire to inhale an enemy, Fire again spits it as a star, crouch to swallow it for its power
- Music: three styles (Bright, Dream, Robot), two tracks each taking turns, picked in Rules; the boss track fades in near a boss and out when it is beaten
- Classic 3D moves: double and triple jump, long jump (crouch + jump while running), backflip (crouch + jump standing), side flip, wall kick, ground pound; Pound held on the ground is a crouch
- Pinch with two fingers in play to zoom the camera in and out (mouse wheel on a computer)
- Chase camera in play (swings behind the hero as he runs; CAM button switches Chase / Free; turning it by hand always works)
- Auto build: Auto button makes a whole stage (Easy one leg, Medium two, Hard three; start, checkpoints, random pieces, boss yard, goal; pieces include glass tubes, rail carts, seesaws, claws and ponds)
- Terrain brush (Terrain tool): Raise, Dig, Smooth, paint Snow or Grass, brush size 1 to 8, Undo; the land is one smooth sheet saved with the stage. Steep snow is a slide: you sit and ride it down. "Snow slide stage" loads Snowslide Peak, a snow mountain with a slide from the summit to the goal
- Water: swim (tap Jump to stroke), coins and enemies can sit under water, ember shots fizzle, frost shots freeze it to ice
- Gizmos: start pad, goal beacon, checkpoint flag, rift gates (4 colours), key doors, power switch, cannon, spring, moving lift (4 ways and up), ladder, updraft, icicle, seesaw, swinging claw, rails with a rail cart (enemies, items and blocks set on a rail ride it too), glass tube
- Stage rules: time limit, clear condition (goal / every coin / every enemy), theme (meadow, desert, snow, night, lava)
- Editor: drag to paint blocks, drag to draw ramps, drag to erase, Move picks up the shape just drawn (arrows, size, scale), extrude, Turn, Type, undo, three views, parts limit, save / load

## Still to build
- Gizmos: more blocks that keep their powers on a rail (bounce, burner, cannon)
- Stage: auto-scroll
- Enemies: more kinds; any enemy riding in a cannon or a box
- Bosses: three more humanoid mech models, so every boss type has its own body
- Power-ups: more suits (climb, dig, shell helmet), extra life
- Other heroes: sword, float, arm cannon, blaster types

- An optional nicer final render
