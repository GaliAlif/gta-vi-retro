class_name StoryData
extends RefCounted

## Central English parody narrative data for "FREQUENCY 4625" across Mini-Leonida.

const MISSIONS := [
	{
		"id": "M1",
		"title": "DEAD AIR",
		"location_key": "m1_diner",
		"payout": 2500,
		"stars_on_loot": 1,
		"clue": "CLUE_PAPER_4625",
		"quiet_beat": "qb_1",
		"intro_high": "Lucia: 'Quick register grab, Jason. Just like we talked about.' Jason: 'In and out. I got the door.'",
		"intro_low": "Lucia: 'Stop dragging your feet.' Jason: 'I just got us clean, don't blow it at a diner.'",
		"outro": "Under the counter sits Jane Vesper's unlabelled suitcase: 'IT IS DONE — 4625'. Radio channel 4625 BUZZ unlocked.",
	},
	{
		"id": "M2",
		"title": "RED SUIT GOLD",
		"location_key": "m2_pawn",
		"payout": 6000,
		"stars_on_loot": 2,
		"panic_timer": 15.0,
		"clue": "CLUE_CHIEF_RED",
		"quiet_beat": "qb_2",
		"intro_high": "Jason: 'Fifteen seconds before their panic switch pops.' Lucia: 'Then we stay tight and make them blink.'",
		"intro_low": "Lucia: 'Pawn ticket says Chief Red. Maybe stop worrying about rent.' Jason: 'You sound just like the billboard.'",
		"outro": "Neon Club billboard flickers: 'WHO'S WATCHING 4625?'. The ghost voice knows the pawn locker.",
	},
	{
		"id": "M3",
		"title": "FLARE & SWITCH",
		"location_key": "m3_start",
		"payout": 9500,
		"stars_on_loot": 2,
		"clue": "CLUE_VAN_ROUTE",
		"intro_high": "Lucia: 'Red flare halts the cash van across Biscayne Bridge—zero shots.' Jason: 'Cleanest trick we've pulled.'",
		"intro_low": "Lucia: 'Just light the flare or shoot the tires.' Jason: 'Whatever gets us across the bridge alive.'",
		"outro": "Only a former city insider could know the exact VCPD wash-van route and bridge timing.",
	},
	{
		"id": "M4",
		"title": "SYNTHETIC TURF",
		"location_key": "m4_arcade",
		"payout": 14000,
		"stars_on_loot": 3,
		"clue": "CLUE_BADGE_LEDGER",
		"quiet_beat": "qb_3",
		"intro_high": "Uncle Bob crackles on radio: 'Watch Crypto & Razz fumbling upstairs—drop into the tunnel now!'",
		"intro_low": "Jason: 'Eight seconds to hold the tunnel gate. Are you coming back for me?'",
		"outro": "Vance's black ledger reveals he framed Chief Red. On 4625, Max Zero slips: 'Red always beats blue.'",
	},
	{
		"id": "M5",
		"title": "GLASS & SALAMI",
		"location_key": "m5_mansion",
		"payout": 18000,
		"stars_on_loot": 3,
		"dump_timer": 60.0,
		"clue": "CLUE_CONCH_GEMS",
		"quiet_beat": "qb_4",
		"intro_high": "Lucia: '2.2-second lasers in the Keys Mansion. Then dump the wrapper in the Everglades.'",
		"intro_low": "Jason: 'Don't leave lunch trash at a vault like amateurs. Sixty seconds to the swamp!'",
		"outro": "The diamonds match Operation Conch — Chief Red's stolen case. Max Zero wants Vance buried.",
	},
	{
		"id": "M6",
		"title": "EMPTY FRAMES",
		"location_key": "m6_gallery",
		"payout": 0,
		"stars_on_loot": 4,
		"clue": "CLUE_MAX_REVEAL",
		"intro_high": "Two Fake Cops hit the Downtown Gallery too. Grab Frame #13 and burn east to Vice Beach Pier!",
		"intro_low": "Lucia: 'One last push at the Pier.' Jason: 'After Vance, we decide who we really are.'",
		"outro": "Capt. Vance falls on the Pier! Static tears Max Zero's mask open — crimson suit collar & pink shades: Chief 'Red' Navarro.",
	},
]

const CLUES := {
	"CLUE_PAPER_4625": "Torn cipher slip from Jane Vesper's suitcase: 'IT IS DONE — 4625'. Unlocks 4625 BUZZ.",
	"CLUE_CHIEF_RED": "Pawn ticket stamped 'CHIEF RED'. Melted shipwreck gold traces back to Key West.",
	"CLUE_VAN_ROUTE": "Hand-drawn bridge manifest showing VCPD's laundered cash van schedule.",
	"CLUE_BADGE_LEDGER": "VCPD black ledger: Capt. Vance framed Chief 'Red' Navarro years ago.",
	"CLUE_CONCH_GEMS": "Operation Conch evidence tag attached to the mansion diamond case.",
	"CLUE_MAX_REVEAL": "MAX ZERO unmasked on the Pier billboard: Chief 'Red' Navarro was pulling the strings.",
}

const QUIET_BEATS := {
	"qb_1": {
		"title": "QUIET BEAT #1 — BUZZER UNDER THE BED",
		"text": "The old Starlite Motel wall hums softly. Jason hides the 4625 receiver beneath the floorboards while Lucia stares out at the pink neon.",
		"safehouse_pref": "sh_motel",
	},
	"qb_2": {
		"title": "QUIET BEAT #2 — RENT OR RUIN",
		"text": "Counting pawn bills by flashlight. Lucia says $50K buys freedom on a boat; Jason says freedom starts when they stop pushing luck.",
		"safehouse_pref": "sh_motel",
	},
	"qb_3": {
		"title": "QUIET BEAT #3 — GLASS SKYLINE",
		"text": "Neon rain taps the glass. 'You waited in that tunnel.' Lucia finally smiles without looking at the radio dial.",
		"safehouse_pref": "sh_loft",
	},
	"qb_4": {
		"title": "QUIET BEAT #4 — FOG OVER THE CYPRESS",
		"text": "Swamp frogs drown out the buzzer. Both pack one small bag—no guns, just a battered ferry ticket to nowhere.",
		"safehouse_pref": "sh_cabin",
	},
}

const ENDINGS := {
	"true_ghosts": {
		"title": "ENDING A — TRUE GHOSTS (RIDE OR DIE)",
		"reward": 30000,
		"text": "From the Radio Tower you broadcast Vance's ledger live across Leonida. Dawn breaks over the Keys—two silhouettes sail past the lighthouse, leaving 4625 silent.",
	},
	"bittersweet": {
		"title": "ENDING A — CATCH THE WAVE (BITTERSWEET)",
		"reward": 30000,
		"text": "The truth clears the airwaves and empties Vance's badge. You both walk free into different tides, wondering what the next station plays.",
	},
	"ames_fracture": {
		"title": "ENDING B — FRAME #13 SOLD (CASH OUT)",
		"reward": 50000,
		"text": "Fifty grand buys chrome, speedboats, and silence—for a week. Heat never sleeps in Leonida, and neither of you turns your back first.",
	},
}

const SIDE_MYSTERY_HINTS := {
	"SM-A": "VESPER'S SUITCASES: Tune radio to 4625 BUZZ (<35 m radar) near Vice Beach south shore, Prison Island jetty, and Vice Keys west beach.",
	"SM-B": "GHOST OF '87: Only after sunset (Neon Night >= 75%). Check Pier Lifeguard bay, then boat or fly to SS Meda Star in Atlantic Ocean S.",
}

static func get_mission(mission_id: String) -> Dictionary:
	for m in MISSIONS:
		if m["id"] == mission_id:
			return m
	return {}

static func get_trust_tier(trust: int) -> String:
	if trust <= 2:
		return "FRACTURED"
	if trust >= 7:
		return "RIDE OR DIE"
	return "HOLDING ON"
