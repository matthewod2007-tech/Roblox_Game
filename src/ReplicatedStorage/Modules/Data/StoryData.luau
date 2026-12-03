--!strict
-- Data/StoryData.luau
-- "Street to Apex" 5-Chapter Story Mode Campaign (32 Events total):
-- Crew Showdowns, 5 Specialty Challenges (Reaction Trial, Dial-In Bracket, Wet Launch,
-- Top-Speed Trap, Sleeper Spec), Best-of-3 Chapter Bosses, Track Unlocks, and Pink-Slip Boss Cars.

local StoryData = {}

-- Speaker portrait presets used by DialogueUI
StoryData.SPEAKERS = {
	Wrench = { Name = "WRENCH", Role = "CHIEF MECHANIC", Color = { 248, 175, 45 }, Initials = "WR" },
	Mina = { Name = "MINA", Role = "CREW STRATEGIST", Color = { 70, 210, 255 }, Initials = "MN" },
	Sven = { Name = "SVEN", Role = "FROSTBITE BOSS", Color = { 120, 205, 255 }, Initials = "SV" },
	Kenji = { Name = "KENJI", Role = "DOCKSIDE BOSS", Color = { 165, 95, 245 }, Initials = "KJ" },
	Sara = { Name = "SARA", Role = "WANGAN PHANTOM", Color = { 255, 85, 195 }, Initials = "SR" },
	BigVic = { Name = "BIG VIC", Role = "IRON HORSE BOSS", Color = { 245, 125, 45 }, Initials = "BV" },
	Rex = { Name = "REX AURELIUS", Role = "SOVEREIGN APEX", Color = { 255, 215, 65 }, Initials = "RX" },
}

StoryData.CHAPTERS = {
	-----------------------------------------------------------------
	-- CHAPTER 1: COLD START (Alpine Frost Highway — Boss: Frostbite Crew)
	-----------------------------------------------------------------
	{
		Id = "ch1_cold_start",
		Index = 1,
		Title = "Ch. 1: Cold Start",
		Subtitle = "Alpine Frost Highway",
		BossCrew = "Frostbite Crew",
		TrackId = "alpine_highway",
		UnlockTrackReward = "harbor_docks",
		BadgeColor = { 120, 205, 255 },
		Events = {
			{
				Id = "ch1_e1",
				Name = "First Ignition",
				Type = "SHOWDOWN",
				TrackId = "alpine_highway",
				DistanceName = "1/8 Mile",
				OpponentId = "rookie",
				PrereqEventId = nil,
				CashReward = 1600,
				RepReward = 40,
				PreDialogue = {
					{ Speaker = "Wrench", Text = "Welcome to the bay, rookie! She's stock for now, but warm those tires in the burnout box and she'll hook." },
					{ Speaker = "Mina", Text = "Frostbite Crew runs this snowy stretch. Beat Koji in a clean 1/8-mile pass to get on their radar." },
				},
				PostDialogue = {
					{ Speaker = "Mina", Text = "Clean launch! Take that cash straight to the Parts Shop—we've got bigger fish up the mountain." },
				},
			},
			{
				Id = "ch1_e2",
				Name = "Green Light Reflex",
				Type = "REACTION_TRIAL",
				TrackId = "alpine_highway",
				DistanceName = "1/8 Mile",
				OpponentId = "kei_delivery",
				PrereqEventId = "ch1_e1",
				Challenge = { MaxRT = 0.250, Label = "WIN + REACTION <= 0.250s" },
				CashReward = 2100,
				RepReward = 55,
				PreDialogue = {
					{ Speaker = "Wrench", Text = "Drag races are won on the tree! Watch the third amber light and snap into 1st under 0.250 seconds." },
				},
				PostDialogue = {
					{ Speaker = "Wrench", Text = "Razor-sharp reaction time! You're starting to cut lights like a pro." },
				},
			},
			{
				Id = "ch1_e3",
				Name = "Snowline Showdown",
				Type = "SHOWDOWN",
				TrackId = "alpine_highway",
				DistanceName = "1/4 Mile",
				OpponentId = "miata_maya",
				PrereqEventId = "ch1_e2",
				CashReward = 2600,
				RepReward = 65,
				PreDialogue = {
					{ Speaker = "Mina", Text = "Time for a full 1/4 mile! Maya's roadster is light, so nail those green-zone shifts." },
				},
				PostDialogue = {
					{ Speaker = "Mina", Text = "Locked it down! Frostbite's boss Sven is watching from the gantry now." },
				},
			},
			{
				Id = "ch1_e4",
				Name = "Frostline Dial-In",
				Type = "DIAL_IN",
				TrackId = "alpine_highway",
				DistanceName = "1/4 Mile",
				OpponentId = "vtec_danny",
				PrereqEventId = "ch1_e3",
				Challenge = { DialMinET = 12.20, DialMaxET = 13.80, Label = "DIAL-IN: 12.20s - 13.80s" },
				CashReward = 3200,
				RepReward = 75,
				PreDialogue = {
					{ Speaker = "Wrench", Text = "Bracket racing! Don't break out too fast—feather the throttle if needed to finish between 12.20s and 13.80s." },
				},
				PostDialogue = {
					{ Speaker = "Wrench", Text = "Right on the dial! Precision throttle control is worth its weight in gold." },
				},
			},
			{
				Id = "ch1_e5",
				Name = "Boss: Sven Gravel-King",
				Type = "BOSS_BO3",
				TrackId = "alpine_highway",
				DistanceName = "1/4 Mile",
				OpponentId = "rally_sven",
				PrereqEventId = "ch1_e4",
				Challenge = { BestOf = 3, Label = "BEST-OF-3 CHAPTER BOSS" },
				CashReward = 6800,
				RepReward = 130,
				UnlockTrackId = "harbor_docks",
				UnlockChapter = 2,
				PreDialogue = {
					{ Speaker = "Sven", Text = "Nobody beats AWD in the snow. Best two out of three—show me if you belong on the highway!" },
					{ Speaker = "Mina", Text = "Beat Sven's Best-of-3 series to unlock Midnight Rain Docks and Chapter 2!" },
				},
				PostDialogue = {
					{ Speaker = "Sven", Text = "Whoa... you actually outran my rally wagon! Midnight Rain Docks is open—and if you dare, race me for my pink slip." },
				},
			},
			{
				Id = "ch1_e6",
				Name = "Pink Slip: Frostbite STI",
				Type = "PINK_SLIP",
				TrackId = "alpine_highway",
				DistanceName = "1/4 Mile",
				OpponentId = "rally_sven",
				PrereqEventId = "ch1_e5",
				Challenge = { Label = "PINK-SLIP: WIN FROSTBITE STI '04!" },
				CashReward = 4200,
				RepReward = 100,
				RewardCarId = "boss_frostbite_wrx",
				PreDialogue = {
					{ Speaker = "Sven", Text = "All or nothing! Beat me one more time and the keys to my custom Frostbite STI '04 are yours." },
				},
				PostDialogue = {
					{ Speaker = "Wrench", Text = "BOOYAH! We just rolled Sven's Frostbite STI straight into your Garage Carousel!" },
				},
			},
		},
	},

	-----------------------------------------------------------------
	-- CHAPTER 2: HARBOR HEAT (Midnight Rain Docks — Boss: Dockside Syndicate)
	-----------------------------------------------------------------
	{
		Id = "ch2_harbor_heat",
		Index = 2,
		Title = "Ch. 2: Harbor Heat",
		Subtitle = "Midnight Rain Docks",
		BossCrew = "Dockside Syndicate",
		TrackId = "harbor_docks",
		UnlockTrackReward = "tokyo_express",
		BadgeColor = { 85, 165, 240 },
		Events = {
			{
				Id = "ch2_e1",
				Name = "Rain on the Tarmac",
				Type = "SHOWDOWN",
				TrackId = "harbor_docks",
				DistanceName = "1/8 Mile",
				OpponentId = "vtec_danny",
				PrereqEventId = "ch1_e5",
				CashReward = 3400,
				RepReward = 75,
				PreDialogue = {
					{ Speaker = "Mina", Text = "Welcome to Midnight Rain Docks. Grip drops to 0.85x in this downpour—slicks and hot tires are mandatory." },
				},
				PostDialogue = {
					{ Speaker = "Mina", Text = "Smooth pass through the spray! Dockside Syndicate knows we're here." },
				},
			},
			{
				Id = "ch2_e2",
				Name = "Wet Launch Mastery",
				Type = "WET_LAUNCH",
				TrackId = "harbor_docks",
				DistanceName = "1/4 Mile",
				OpponentId = "euro_lukas",
				PrereqEventId = "ch2_e1",
				Challenge = { MaxSixtyFt = 2.35, Label = "WIN + 60FT <= 2.35s (WET)" },
				CashReward = 4100,
				RepReward = 90,
				PreDialogue = {
					{ Speaker = "Wrench", Text = "Heat your tires to 85-100% in the Burnout Box! You need a 60-foot split under 2.35s on wet concrete." },
				},
				PostDialogue = {
					{ Speaker = "Wrench", Text = "Hooked like dry VHT! That burnout box heat makes all the difference." },
				},
			},
			{
				Id = "ch2_e3",
				Name = "Container Alley Sleeper",
				Type = "SLEEPER_SPEC",
				TrackId = "harbor_docks",
				DistanceName = "1/4 Mile",
				OpponentId = "drift_kenji",
				PrereqEventId = "ch2_e2",
				Challenge = { MaxRating = 285, Label = "WIN WITH CAR RATING <= 285" },
				CashReward = 4900,
				RepReward = 100,
				PreDialogue = {
					{ Speaker = "Mina", Text = "Sleeper Spec rules! Dockside caps this run at Rating 285 or lower—tune your gears and let driver skill talk." },
				},
				PostDialogue = {
					{ Speaker = "Mina", Text = "Out-drove them on a strict class budget! That's pure tuning mastery." },
				},
			},
			{
				Id = "ch2_e4",
				Name = "Sodium Reflex Trial",
				Type = "REACTION_TRIAL",
				TrackId = "harbor_docks",
				DistanceName = "1/8 Mile",
				OpponentId = "tuner",
				PrereqEventId = "ch2_e3",
				Challenge = { MaxRT = 0.180, Label = "WIN + REACTION <= 0.180s" },
				CashReward = 5500,
				RepReward = 110,
				PreDialogue = {
					{ Speaker = "Wrench", Text = "Short 1/8-mile sprint under the floodlights. Cut a reaction light under 0.180s and beat Ren!" },
				},
				PostDialogue = {
					{ Speaker = "Wrench", Text = "Lightning reflexes! Kenji's calling you out at Pier 4." },
				},
			},
			{
				Id = "ch2_e5",
				Name = "Boss: Kenji Takahashi",
				Type = "BOSS_BO3",
				TrackId = "harbor_docks",
				DistanceName = "1/4 Mile",
				OpponentId = "drift_kenji",
				PrereqEventId = "ch2_e4",
				Challenge = { BestOf = 3, Label = "BEST-OF-3 CHAPTER BOSS" },
				CashReward = 11500,
				RepReward = 185,
				UnlockTrackId = "tokyo_express",
				UnlockChapter = 3,
				PreDialogue = {
					{ Speaker = "Kenji", Text = "The docks belong to the Syndicate. Survive my widebody S15 in a Best-of-3 if you want the expressway pass!" },
				},
				PostDialogue = {
					{ Speaker = "Kenji", Text = "Respect... you owned the rain tonight. Neon Bay Expressway is yours—and I'm waiting if you want my pink slip." },
				},
			},
			{
				Id = "ch2_e6",
				Name = "Pink Slip: Dockside Spec-R",
				Type = "PINK_SLIP",
				TrackId = "harbor_docks",
				DistanceName = "1/4 Mile",
				OpponentId = "drift_kenji",
				PrereqEventId = "ch2_e5",
				Challenge = { Label = "PINK-SLIP: WIN DOCKSIDE SPEC-R!" },
				CashReward = 6800,
				RepReward = 145,
				RewardCarId = "boss_dockside_s15",
				PreDialogue = {
					{ Speaker = "Kenji", Text = "One clean pass for the title to my Dockside Spec-R '99. Show me everything you've got!" },
				},
				PostDialogue = {
					{ Speaker = "Mina", Text = "Keys secured! Kenji's widebody Spec-R is parked in your garage!" },
				},
			},
		},
	},

	-----------------------------------------------------------------
	-- CHAPTER 3: NEON MIDNIGHT (Neon Bay Expressway — Boss: Wangan Phantoms)
	-----------------------------------------------------------------
	{
		Id = "ch3_neon_midnight",
		Index = 3,
		Title = "Ch. 3: Neon Midnight",
		Subtitle = "Neon Bay Expressway",
		BossCrew = "Wangan Phantoms",
		TrackId = "tokyo_express",
		UnlockTrackReward = "coastal_bridge",
		BadgeColor = { 235, 85, 205 },
		Events = {
			{
				Id = "ch3_e1",
				Name = "Elevated Rush",
				Type = "SHOWDOWN",
				TrackId = "tokyo_express",
				DistanceName = "1/4 Mile",
				OpponentId = "tuner",
				PrereqEventId = "ch2_e5",
				CashReward = 6200,
				RepReward = 115,
				PreDialogue = {
					{ Speaker = "Mina", Text = "Neon Bay Expressway! Dry asphalt, glowing skyline, and 1/2-mile highway pulls. Start by taking down Ren." },
				},
				PostDialogue = {
					{ Speaker = "Mina", Text = "Phantoms are scrambling! Watch out for Akira's screaming 9,200 RPM rotary next." },
				},
			},
			{
				Id = "ch3_e2",
				Name = "9,000 RPM Rotary",
				Type = "SHOWDOWN",
				TrackId = "tokyo_express",
				DistanceName = "1/4 Mile",
				OpponentId = "rotor_akira",
				PrereqEventId = "ch3_e1",
				CashReward = 7000,
				RepReward = 130,
				PreDialogue = {
					{ Speaker = "Wrench", Text = "Akira's RX-7 hits NOS halfway down the strip—pack your own bottle or big boost!" },
				},
				PostDialogue = {
					{ Speaker = "Wrench", Text = "Left that rotary in your mirror! Now let's stretch your legs on the 1/2 mile." },
				},
			},
			{
				Id = "ch3_e3",
				Name = "Wangan 155 MPH Trap",
				Type = "TOP_SPEED_TRAP",
				TrackId = "tokyo_express",
				DistanceName = "1/2 Mile",
				OpponentId = "wangan_sara",
				PrereqEventId = "ch3_e2",
				Challenge = { MinTrapMPH = 155, Label = "WIN + TRAP SPEED >= 155 MPH" },
				CashReward = 8200,
				RepReward = 145,
				PreDialogue = {
					{ Speaker = "Wrench", Text = "Half-mile top-speed test! Tune taller 5th & 6th gears if you hit redline early—cross at 155+ MPH!" },
				},
				PostDialogue = {
					{ Speaker = "Wrench", Text = "Blistering trap speed! Your aero and gearing are dialed for highway wars." },
				},
			},
			{
				Id = "ch3_e4",
				Name = "Midnight Dial-In",
				Type = "DIAL_IN",
				TrackId = "tokyo_express",
				DistanceName = "1/4 Mile",
				OpponentId = "rotor_akira",
				PrereqEventId = "ch3_e3",
				Challenge = { DialMinET = 9.60, DialMaxET = 11.20, Label = "DIAL-IN: 9.60s - 11.20s" },
				CashReward = 8600,
				RepReward = 150,
				PreDialogue = {
					{ Speaker = "Mina", Text = "Midnight bracket rules: land your 1/4-mile pass strictly between 9.60s and 11.20s!" },
				},
				PostDialogue = {
					{ Speaker = "Mina", Text = "Dead-center in the window! You're untouchable under pressure." },
				},
			},
			{
				Id = "ch3_e5",
				Name = "Phantom Sleeper Spec",
				Type = "SLEEPER_SPEC",
				TrackId = "tokyo_express",
				DistanceName = "1/4 Mile",
				OpponentId = "wangan_sara",
				PrereqEventId = "ch3_e4",
				Challenge = { MaxRating = 390, Label = "WIN WITH CAR RATING <= 390" },
				CashReward = 9600,
				RepReward = 160,
				PreDialogue = {
					{ Speaker = "Wrench", Text = "Street sleeper shootout: Rating cap is 390. Equip 2-Step Launch Control to jump Sara off the line!" },
				},
				PostDialogue = {
					{ Speaker = "Wrench", Text = "Sara's furious—she wants a full Best-of-3 on the 1/2-mile expressway!" },
				},
			},
			{
				Id = "ch3_e6",
				Name = "Boss: Sara Fujimoto",
				Type = "BOSS_BO3",
				TrackId = "tokyo_express",
				DistanceName = "1/2 Mile",
				OpponentId = "wangan_sara",
				PrereqEventId = "ch3_e5",
				Challenge = { BestOf = 3, Label = "BEST-OF-3 CHAPTER BOSS" },
				CashReward = 20000,
				RepReward = 260,
				UnlockTrackId = "coastal_bridge",
				UnlockChapter = 4,
				PreDialogue = {
					{ Speaker = "Sara", Text = "You've got nerve challenging the Wangan Phantoms on our own expressway. Best-of-3—let's see your top end!" },
				},
				PostDialogue = {
					{ Speaker = "Sara", Text = "Unbelievable pull! Sunset Pacific Bridge is unlocked—and my GT-R is up for grabs if you want a Pink-Slip run." },
				},
			},
			{
				Id = "ch3_e7",
				Name = "Pink Slip: Phantom GT-R",
				Type = "PINK_SLIP",
				TrackId = "tokyo_express",
				DistanceName = "1/4 Mile",
				OpponentId = "wangan_sara",
				PrereqEventId = "ch3_e6",
				Challenge = { Label = "PINK-SLIP: WIN WANGAN PHANTOM GT-R!" },
				CashReward = 12000,
				RepReward = 200,
				RewardCarId = "boss_wangan_gtr",
				PreDialogue = {
					{ Speaker = "Sara", Text = "One race. My Wangan Phantom GT-R on the line. Don't blink!" },
				},
				PostDialogue = {
					{ Speaker = "Mina", Text = "INCREDIBLE! Sara's S-Class Wangan Phantom GT-R is officially yours!" },
				},
			},
		},
	},

	-----------------------------------------------------------------
	-- CHAPTER 4: COASTLINE THUNDER (Sunset Pacific Bridge — Boss: Iron Horse V8 Club)
	-----------------------------------------------------------------
	{
		Id = "ch4_coastline_thunder",
		Index = 4,
		Title = "Ch. 4: Coastline Thunder",
		Subtitle = "Sunset Pacific Bridge",
		BossCrew = "Iron Horse V8 Club",
		TrackId = "coastal_bridge",
		UnlockTrackReward = "pro_dragway",
		BadgeColor = { 255, 150, 75 },
		Events = {
			{
				Id = "ch4_e1",
				Name = "Golden Hour Muscle",
				Type = "SHOWDOWN",
				TrackId = "coastal_bridge",
				DistanceName = "1/4 Mile",
				OpponentId = "snake_cole",
				PrereqEventId = "ch3_e6",
				CashReward = 10500,
				RepReward = 175,
				PreDialogue = {
					{ Speaker = "Mina", Text = "Sunset Pacific Bridge! Iron Horse V8 Club owns this span with blown muscle and raw torque." },
				},
				PostDialogue = {
					{ Speaker = "Mina", Text = "Cole's Cobra couldn't hang! Watch out for Hank's AWD Syclone truck next." },
				},
			},
			{
				Id = "ch4_e2",
				Name = "Boosted Pickup Ambush",
				Type = "REACTION_TRIAL",
				TrackId = "coastal_bridge",
				DistanceName = "1/4 Mile",
				OpponentId = "truck_hank",
				PrereqEventId = "ch4_e1",
				Challenge = { MaxRT = 0.140, Label = "WIN + REACTION <= 0.140s" },
				CashReward = 12000,
				RepReward = 190,
				PreDialogue = {
					{ Speaker = "Wrench", Text = "Hank's Syclone leaves hard! Cut a pro-grade reaction light under 0.140s and beat him to the gantry!" },
				},
				PostDialogue = {
					{ Speaker = "Wrench", Text = "Left him sleeping at the tree! That's how you beat an AWD launcher." },
				},
			},
			{
				Id = "ch4_e3",
				Name = "Pacific 185 MPH Pull",
				Type = "TOP_SPEED_TRAP",
				TrackId = "coastal_bridge",
				DistanceName = "1/2 Mile",
				OpponentId = "supra_elena",
				PrereqEventId = "ch4_e2",
				Challenge = { MinTrapMPH = 185, Label = "WIN + TRAP SPEED >= 185 MPH" },
				CashReward = 14200,
				RepReward = 210,
				PreDialogue = {
					{ Speaker = "Mina", Text = "Half-mile bridge blast against Elena's 2JZ Supra! Win AND break 185 MPH at the speed trap." },
				},
				PostDialogue = {
					{ Speaker = "Mina", Text = "Shattered the bridge speed trap! One more lieutenant before Big Vic." },
				},
			},
			{
				Id = "ch4_e4",
				Name = "Viper Bridge Duel",
				Type = "SHOWDOWN",
				TrackId = "coastal_bridge",
				DistanceName = "1/4 Mile",
				OpponentId = "viper_dante",
				PrereqEventId = "ch4_e3",
				CashReward = 16000,
				RepReward = 225,
				PreDialogue = {
					{ Speaker = "Wrench", Text = "Dante's V10 Viper pulls hard in 3rd and 4th. Save your NOS for the back half of the track!" },
				},
				PostDialogue = {
					{ Speaker = "Wrench", Text = "Big Vic is rolling up to the bridge towers in his blown '70 Charger. Time for the big dance!" },
				},
			},
			{
				Id = "ch4_e5",
				Name = "Boss: Big Vic Vance",
				Type = "BOSS_BO3",
				TrackId = "coastal_bridge",
				DistanceName = "1/4 Mile",
				OpponentId = "dragking",
				PrereqEventId = "ch4_e4",
				Challenge = { BestOf = 3, Label = "BEST-OF-3 CHAPTER BOSS" },
				CashReward = 33000,
				RepReward = 340,
				UnlockTrackId = "pro_dragway",
				UnlockChapter = 5,
				PreDialogue = {
					{ Speaker = "BigVic", Text = "Nothing beats cubic inches and a roots blower, kid! Best-of-3 across the bridge—let's hear some thunder!" },
				},
				PostDialogue = {
					{ Speaker = "BigVic", Text = "Haha! Now THAT'S horsepower! Apex Pro Dragway just sent your invite—and come back for my Charger's pink slip!" },
				},
			},
			{
				Id = "ch4_e6",
				Name = "Pink Slip: Iron Horse '70",
				Type = "PINK_SLIP",
				TrackId = "coastal_bridge",
				DistanceName = "1/4 Mile",
				OpponentId = "dragking",
				PrereqEventId = "ch4_e5",
				Challenge = { Label = "PINK-SLIP: WIN IRON HORSE BLOWN '70!" },
				CashReward = 18500,
				RepReward = 260,
				RewardCarId = "boss_ironhorse_hemi",
				PreDialogue = {
					{ Speaker = "BigVic", Text = "Pink slips on the hood! Beat my blown Hemi straight up and she's yours to keep." },
				},
				PostDialogue = {
					{ Speaker = "Wrench", Text = "WHOA! A 1,360 HP blown R1-Class Iron Horse '70 just joined your fleet!" },
				},
			},
		},
	},

	-----------------------------------------------------------------
	-- CHAPTER 5: THE APEX CROWN (Pro Dragway & Salt Flats — Boss: Sovereign Apex)
	-----------------------------------------------------------------
	{
		Id = "ch5_apex_crown",
		Index = 5,
		Title = "Ch. 5: The Apex Crown",
		Subtitle = "Pro Dragway & Salt Flats",
		BossCrew = "Sovereign Apex",
		TrackId = "pro_dragway",
		UnlockTrackReward = "salt_flats",
		BadgeColor = { 255, 215, 65 },
		Events = {
			{
				Id = "ch5_e1",
				Name = "VHT Championship Prep",
				Type = "SHOWDOWN",
				TrackId = "pro_dragway",
				DistanceName = "1/4 Mile",
				OpponentId = "zilla_hiro",
				PrereqEventId = "ch4_e5",
				CashReward = 19500,
				RepReward = 240,
				PreDialogue = {
					{ Speaker = "Mina", Text = "Apex Pro Dragway! 1.15x VHT prepped grip, packed grandstands, and Sovereign Apex waiting at the summit." },
				},
				PostDialogue = {
					{ Speaker = "Mina", Text = "Godzilla went down! The crowd is on their feet." },
				},
			},
			{
				Id = "ch5_e2",
				Name = "Pro Tree Laser Reflex",
				Type = "REACTION_TRIAL",
				TrackId = "pro_dragway",
				DistanceName = "1/4 Mile",
				OpponentId = "v10_marcus",
				PrereqEventId = "ch5_e1",
				Challenge = { MaxRT = 0.110, Label = "WIN + REACTION <= 0.110s" },
				CashReward = 23000,
				RepReward = 265,
				PreDialogue = {
					{ Speaker = "Wrench", Text = "Pro-tree precision! Cut a 0.110s reaction or faster against Marcus's V10 GT!" },
				},
				PostDialogue = {
					{ Speaker = "Wrench", Text = "Pure championship reflexes! One dial-in win unlocks the Mirage Salt Flats!" },
				},
			},
			{
				Id = "ch5_e3",
				Name = "Outlaw Bracket Dial-In",
				Type = "DIAL_IN",
				TrackId = "pro_dragway",
				DistanceName = "1/4 Mile",
				OpponentId = "boss",
				PrereqEventId = "ch5_e2",
				Challenge = { DialMinET = 6.10, DialMaxET = 7.45, Label = "DIAL-IN: 6.10s - 7.45s" },
				CashReward = 28000,
				RepReward = 300,
				UnlockTrackId = "salt_flats",
				PreDialogue = {
					{ Speaker = "Mina", Text = "Outlaw dial-in qualifier! Run between 6.10s and 7.45s on the VHT strip to unlock Mirage Salt Flats!" },
				},
				PostDialogue = {
					{ Speaker = "Mina", Text = "Mirage Salt Flats unlocked! Time for a full 1-Mile land-speed run!" },
				},
			},
			{
				Id = "ch5_e4",
				Name = "Bonneville 225 MPH Trap",
				Type = "TOP_SPEED_TRAP",
				TrackId = "salt_flats",
				DistanceName = "1 Mile",
				OpponentId = "venom_jax",
				PrereqEventId = "ch5_e3",
				Challenge = { MinTrapMPH = 225, Label = "WIN + TRAP SPEED >= 225 MPH" },
				CashReward = 36000,
				RepReward = 330,
				PreDialogue = {
					{ Speaker = "Wrench", Text = "5,280 feet of blinding white salt! Thin air drops aero drag—break 225 MPH and beat Jax!" },
				},
				PostDialogue = {
					{ Speaker = "Wrench", Text = "225+ MPH across the flats!! Only Sovereign Apex's inner circle remains." },
				},
			},
			{
				Id = "ch5_e5",
				Name = "Apex Vanguard Showdown",
				Type = "SHOWDOWN",
				TrackId = "pro_dragway",
				DistanceName = "1/4 Mile",
				OpponentId = "rail_kane",
				PrereqEventId = "ch5_e4",
				CashReward = 48000,
				RepReward = 385,
				PreDialogue = {
					{ Speaker = "Mina", Text = "Kane's 5-second Pro-Mod Rail Dragster guards the final gate. Bring everything your garage can build!" },
				},
				PostDialogue = {
					{ Speaker = "Mina", Text = "You beat a Pro-Mod rail! Rex Aurelius himself is staging in the left lane." },
				},
			},
			{
				Id = "ch5_e6",
				Name = "Final Boss: Rex Aurelius",
				Type = "BOSS_BO3",
				TrackId = "pro_dragway",
				DistanceName = "1/4 Mile",
				OpponentId = "sovereign_rex",
				PrereqEventId = "ch5_e5",
				Challenge = { BestOf = 3, Label = "BEST-OF-3 GRAND FINALE" },
				CashReward = 98000,
				RepReward = 650,
				PreDialogue = {
					{ Speaker = "Rex", Text = "From a snowy street hatch to the championship lights. Best-of-3 for the Apex Crown—show me a legend!" },
				},
				PostDialogue = {
					{ Speaker = "Rex", Text = "The crown is yours, Champion! One last run on the 1-Mile Salt Flats if you want the keys to my Sovereign Crown X." },
				},
			},
			{
				Id = "ch5_e7",
				Name = "Pink Slip: Sovereign Crown X",
				Type = "PINK_SLIP",
				TrackId = "salt_flats",
				DistanceName = "1 Mile",
				OpponentId = "sovereign_rex",
				PrereqEventId = "ch5_e6",
				Challenge = { Label = "PINK-SLIP: WIN SOVEREIGN CROWN X!" },
				CashReward = 70000,
				RepReward = 550,
				RewardCarId = "boss_sovereign_x",
				PreDialogue = {
					{ Speaker = "Rex", Text = "One mile of pure salt. Beat me across the horizon and my 3,280 HP Sovereign Crown X is yours forever!" },
				},
				PostDialogue = {
					{ Speaker = "Wrench", Text = "WE DID IT! Street rookie to Sovereign Apex Champion—with the Crown X sitting in your garage!" },
					{ Speaker = "Mina", Text = "Every chapter cleared, every boss dethroned. The strip belongs to you!" },
				},
			},
		},
	},
}

-- Story Branching Choice Points (2 per Chapter = 10 total)
-- Each Choice offers meaningful dialogue flavor, Cash/Rep/Collectible rewards, or Risky Stakes!
StoryData.CHOICES = {
	{
		Id = "choice_ch1_mid",
		ChapterIndex = 1,
		TriggerEventId = "ch1_e3",
		Speaker = "Wrench",
		Prompt = "Frostbite scouts are watching from the overpass. How do you want to play this run?",
		Options = {
			{
				Id = "opt_ch1_mid_cash",
				Label = "TAKE SIDE BET (+$600)",
				Description = "Pocket a quick street side-wager before launching.",
				RewardFlavor = "CASH",
				BonusCash = 600,
				FollowUpLine = "Smart—cash buys cams and slicks. Let's cash in!",
			},
			{
				Id = "opt_ch1_mid_rep",
				Label = "CALL OUT SVEN (+80 REP)",
				Description = "Send a bold challenge up the mountain for crew respect.",
				RewardFlavor = "REP",
				BonusRep = 80,
				FollowUpLine = "Bold move! Word just hit Frostbite HQ—now back it up on the strip!",
			},
		},
	},
	{
		Id = "choice_ch1_boss",
		ChapterIndex = 1,
		TriggerEventId = "ch1_e6",
		Speaker = "Sven",
		Prompt = "You want my Frostbite WRX pink slip? Name your terms before we stage.",
		Options = {
			{
				Id = "opt_ch1_boss_stakes",
				Label = "HIGH STAKES (+50% BOSS CASH)",
				Description = "Raise the first-clear prize purse by 50% if you defeat Sven!",
				RewardFlavor = "RISK_STAKES",
				RiskCashMult = 1.50,
				FollowUpLine = "Hah! Cold nerves on icy asphalt—I respect it. Double the pot!",
			},
			{
				Id = "opt_ch1_boss_honor",
				Label = "RACE FOR HONOR (CREST + REP)",
				Description = "Earn +100 REP & unlock the Frostbite Alpine Crest collectible.",
				RewardFlavor = "COSMETIC",
				BonusRep = 100,
				UnlockCollectibleId = "col_frostbite_crest",
				FollowUpLine = "Pure driving, no gimmicks. Take our Frostbite Crest—show me what you've got!",
			},
		},
	},
	{
		Id = "choice_ch2_mid",
		ChapterIndex = 2,
		TriggerEventId = "ch2_e3",
		Speaker = "Mina",
		Prompt = "Dockside crew offered to sponsor our tire warmers—or we can run independent.",
		Options = {
			{
				Id = "opt_ch2_mid_cash",
				Label = "ACCEPT SPONSOR (+$1,200)",
				Description = "Take the Harbor tuner grant immediately.",
				RewardFlavor = "CASH",
				BonusCash = 1200,
				FollowUpLine = "Funding secured! Spend it wisely before the rain gets heavier.",
			},
			{
				Id = "opt_ch2_mid_rep",
				Label = "STAY INDEPENDENT (+120 REP)",
				Description = "Turn down the strings and build pure street credibility.",
				RewardFlavor = "REP",
				BonusRep = 120,
				FollowUpLine = "No strings attached. The whole docks just heard your name!",
			},
		},
	},
	{
		Id = "choice_ch2_boss",
		ChapterIndex = 2,
		TriggerEventId = "ch2_e6",
		Speaker = "Kenji",
		Prompt = "Rain is pouring on the piers. Play it safe or raise the harbor wager?",
		Options = {
			{
				Id = "opt_ch2_boss_stakes",
				Label = "HARBOR WAGER (+50% BOSS CASH)",
				Description = "Boost first-clear boss payout by 50% in the wet!",
				RewardFlavor = "RISK_STAKES",
				RiskCashMult = 1.50,
				FollowUpLine = "Fearless in the rain! Winner takes the whole dockside pot.",
			},
			{
				Id = "opt_ch2_boss_token",
				Label = "DRIFTER'S PACT (TOKEN + REP)",
				Description = "Earn +140 REP & unlock the Dockside Harbor Token collectible.",
				RewardFlavor = "COSMETIC",
				BonusRep = 140,
				UnlockCollectibleId = "col_dockside_token",
				FollowUpLine = "You drive with soul. Keep this Dockside Token—see you at the lights.",
			},
		},
	},
	{
		Id = "choice_ch3_mid",
		ChapterIndex = 3,
		TriggerEventId = "ch3_e3",
		Speaker = "Mina",
		Prompt = "Tokyo midnight underground stream is live! Hype the crowd or lock in quietly?",
		Options = {
			{
				Id = "opt_ch3_mid_cash",
				Label = "STREAM BOUNTY (+$2,200)",
				Description = "Collect live viewer bounty cash right now.",
				RewardFlavor = "CASH",
				BonusCash = 2200,
				FollowUpLine = "Chat just funded our next turbo upgrade! Light up the expressway!",
			},
			{
				Id = "opt_ch3_mid_rep",
				Label = "MIDNIGHT MYTH (+180 REP)",
				Description = "Stay masked and let your trap speed speak for itself.",
				RewardFlavor = "REP",
				BonusRep = 180,
				FollowUpLine = "The Wangan whispers love a phantom. Let's fly.",
			},
		},
	},
	{
		Id = "choice_ch3_boss",
		ChapterIndex = 3,
		TriggerEventId = "ch3_e6",
		Speaker = "Sara",
		Prompt = "Neon lights, twin turbos, zero mercy. What are we really racing for tonight?",
		Options = {
			{
				Id = "opt_ch3_boss_stakes",
				Label = "MIDNIGHT POT (+50% BOSS CASH)",
				Description = "Add a +50% high-stakes purse to Sara's boss payout!",
				RewardFlavor = "RISK_STAKES",
				RiskCashMult = 1.50,
				FollowUpLine = "Now that gets my pulse up! Don't blink past 180 MPH.",
			},
			{
				Id = "opt_ch3_boss_tag",
				Label = "WANGAN LEGEND (TAG + REP)",
				Description = "Earn +200 REP & unlock the Wangan Neon Tag collectible.",
				RewardFlavor = "COSMETIC",
				BonusRep = 200,
				UnlockCollectibleId = "col_wangan_neon_tag",
				FollowUpLine = "Take my Neon Tag—only true Wangan royalty earns one.",
			},
		},
	},
	{
		Id = "choice_ch4_mid",
		ChapterIndex = 4,
		TriggerEventId = "ch4_e3",
		Speaker = "Wrench",
		Prompt = "Iron Horse muscle crews are trash-talking our build on the bridge.",
		Options = {
			{
				Id = "opt_ch4_mid_cash",
				Label = "GRUDGE BET (+$3,500)",
				Description = "Take their grudge money right on the staging lanes.",
				RewardFlavor = "CASH",
				BonusCash = 3500,
				FollowUpLine = "Easy money—nothing talks louder than taillights!",
			},
			{
				Id = "opt_ch4_mid_rep",
				Label = "EARN THEIR RESPECT (+250 REP)",
				Description = "Shake hands and settle it strictly on the Christmas tree.",
				RewardFlavor = "REP",
				BonusRep = 250,
				FollowUpLine = "Class act. Even Big Vic's crew is nodding.",
			},
		},
	},
	{
		Id = "choice_ch4_boss",
		ChapterIndex = 4,
		TriggerEventId = "ch4_e6",
		Speaker = "BigVic",
		Prompt = "Supercharged Hemi thunder on the Coastal Bridge! Want extra stakes, kid?",
		Options = {
			{
				Id = "opt_ch4_boss_stakes",
				Label = "ALL-IN BRIDGE (+50% BOSS CASH)",
				Description = "Boost Big Vic's first-clear cash purse by 50%!",
				RewardFlavor = "RISK_STAKES",
				RiskCashMult = 1.50,
				FollowUpLine = "HA! That's the grit I like! Let the V8s roar!",
			},
			{
				Id = "opt_ch4_boss_buckle",
				Label = "IRON CODE (BUCKLE + REP)",
				Description = "Earn +280 REP & unlock the Iron Horse Belt Buckle collectible.",
				RewardFlavor = "COSMETIC",
				BonusRep = 280,
				UnlockCollectibleId = "col_ironhorse_buckle",
				FollowUpLine = "Here's an Iron Horse Buckle—earn the right to wear it!",
			},
		},
	},
	{
		Id = "choice_ch5_mid",
		ChapterIndex = 5,
		TriggerEventId = "ch5_e4",
		Speaker = "Mina",
		Prompt = "Bonneville Salt Flats—one full mile at hypercar velocity. Final prep call?",
		Options = {
			{
				Id = "opt_ch5_mid_cash",
				Label = "APEX TELEMETRY GRANT (+$6,000)",
				Description = "Sell our aero data to the Pro Dragway lab for instant cash.",
				RewardFlavor = "CASH",
				BonusCash = 6000,
				FollowUpLine = "Six grand wired! Time to break the sound barrier on the salt.",
			},
			{
				Id = "opt_ch5_mid_rep",
				Label = "KEEP SECRETS IN-HOUSE (+350 REP)",
				Description = "Guard Wrench's tune and cement our crew's legacy.",
				RewardFlavor = "REP",
				BonusRep = 350,
				FollowUpLine = "Wrench is grinning ear to ear. Let's make history!",
			},
		},
	},
	{
		Id = "choice_ch5_boss",
		ChapterIndex = 5,
		TriggerEventId = "ch5_e7",
		Speaker = "Rex",
		Prompt = "The Apex Crown and my Sovereign-X on the line. How will you claim the throne?",
		Options = {
			{
				Id = "opt_ch5_boss_stakes",
				Label = "APEX JACKPOT (+50% FINALE CASH)",
				Description = "Boost the Grand Finale first-clear purse by 50%!",
				RewardFlavor = "RISK_STAKES",
				RiskCashMult = 1.50,
				FollowUpLine = "A champion's wager. Stage your car—history watches now.",
			},
			{
				Id = "opt_ch5_boss_signet",
				Label = "SOVEREIGN OATH (SIGNET + REP)",
				Description = "Earn +500 REP & unlock the Sovereign Apex Signet collectible.",
				RewardFlavor = "COSMETIC",
				BonusRep = 500,
				UnlockCollectibleId = "col_sovereign_signet",
				FollowUpLine = "Accept the Sovereign Signet. Show the world why you belong at the Apex!",
			},
		},
	},
}

-- Hidden Story Collectibles (12 total: 7 secret race feats + 5 iconic chapter choices)
StoryData.COLLECTIBLES = {
	{
		Id = "col_hair_trigger",
		Name = "Hair-Trigger Reflex",
		Category = "SECRET FEAT",
		Hint = "Cut a razor-sharp <= 0.050s Reaction Time in any Story win.",
		BadgeColor = { 85, 245, 165 },
	},
	{
		Id = "col_shift_savant",
		Name = "Shift Savant",
		Category = "SECRET FEAT",
		Hint = "Land 4 or more Perfect Shifts in a single Story victory.",
		BadgeColor = { 105, 205, 255 },
	},
	{
		Id = "col_200_mph",
		Name = "200 MPH Club Patch",
		Category = "SECRET FEAT",
		Hint = "Break 200 MPH trap speed during a Story race.",
		BadgeColor = { 255, 145, 75 },
	},
	{
		Id = "col_sub_nine",
		Name = "Sub-9 Second Ticket",
		Category = "SECRET FEAT",
		Hint = "Run a <= 9.000s 1/4-mile pass in Story Mode.",
		BadgeColor = { 255, 85, 195 },
	},
	{
		Id = "col_rain_master",
		Name = "Rain Master Emblem",
		Category = "SECRET FEAT",
		Hint = "Win on Harbor Docks with a <= 1.85s 60-foot launch.",
		BadgeColor = { 90, 175, 255 },
	},
	{
		Id = "col_clean_sweep",
		Name = "Untouchable Challenger",
		Category = "SECRET FEAT",
		Hint = "Sweep any Chapter Boss 2-0 in a Best-of-3 series.",
		BadgeColor = { 255, 215, 65 },
	},
	{
		Id = "col_apex_legend",
		Name = "Apex Street Legend",
		Category = "CAMPAIGN",
		Hint = "Defeat Rex Aurelius to clear all 5 Story Chapters.",
		BadgeColor = { 255, 232, 95 },
	},
	{
		Id = "col_frostbite_crest",
		Name = "Frostbite Alpine Crest",
		Category = "STORY CHOICE",
		Hint = "Choose Honor during Chapter 1's showdown with Sven.",
		BadgeColor = { 120, 205, 255 },
	},
	{
		Id = "col_dockside_token",
		Name = "Dockside Harbor Token",
		Category = "STORY CHOICE",
		Hint = "Forge the Drifter's Pact with Kenji in Chapter 2.",
		BadgeColor = { 165, 95, 245 },
	},
	{
		Id = "col_wangan_neon_tag",
		Name = "Wangan Neon Tag",
		Category = "STORY CHOICE",
		Hint = "Accept Sara's Wangan Legend challenge in Chapter 3.",
		BadgeColor = { 255, 85, 195 },
	},
	{
		Id = "col_ironhorse_buckle",
		Name = "Iron Horse Belt Buckle",
		Category = "STORY CHOICE",
		Hint = "Uphold the Iron Code against Big Vic in Chapter 4.",
		BadgeColor = { 245, 125, 45 },
	},
	{
		Id = "col_sovereign_signet",
		Name = "Sovereign Apex Signet",
		Category = "STORY CHOICE",
		Hint = "Swear the Sovereign Oath with Rex Aurelius in Chapter 5.",
		BadgeColor = { 255, 215, 65 },
	},
}

function StoryData.GetChoiceForEvent(eventId: string): any?
	for _, ch in ipairs(StoryData.CHOICES) do
		if ch.TriggerEventId == eventId then
			return ch
		end
	end
	return nil
end

function StoryData.FindChoiceById(choiceId: string): any?
	for _, ch in ipairs(StoryData.CHOICES) do
		if ch.Id == choiceId then
			return ch
		end
	end
	return nil
end

function StoryData.FindCollectibleById(colId: string): any?
	for _, col in ipairs(StoryData.COLLECTIBLES) do
		if col.Id == colId then
			return col
		end
	end
	return nil
end

function StoryData.GetSpeaker(speakerKey: string): any
	return StoryData.SPEAKERS[speakerKey] or StoryData.SPEAKERS.Mina
end

function StoryData.FindChapterById(chapterId: string): any?
	for _, ch in ipairs(StoryData.CHAPTERS) do
		if ch.Id == chapterId then
			return ch
		end
	end
	return nil
end

function StoryData.FindEventById(eventId: string): (any?, any?)
	for _, ch in ipairs(StoryData.CHAPTERS) do
		if ch.Events then
			for _, ev in ipairs(ch.Events) do
				if ev.Id == eventId then
					return ev, ch
				end
			end
		end
	end
	return nil, nil
end

function StoryData.GetTotalEventCount(): number
	local count = 0
	for _, ch in ipairs(StoryData.CHAPTERS) do
		count += #(ch.Events or {})
	end
	return count
end

return StoryData
