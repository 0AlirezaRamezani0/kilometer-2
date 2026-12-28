class_name RioTrackData
extends RefCounted

## Gameplay centreline of the ACTIVE Rio de Janeiro race map.
##
## Source of truth: the delivered Rio package `Race map (476)`
##   GLB/rio_track.glb            (visual + 3 collision bodies, metres, origin at world 0)
##   DOCS/Track_Centerline.csv    (1 433.35 m closed loop, 478 gameplay samples every ~3 m)
##   GODOT/RioTrack_Triggers.tscn (4 gate volumes: start/finish at s = 1093.37 m + 3 checkpoints)
##
## Units: metres, Godot space, Y up. Unlike the retired diorama-based data this
## data keeps the REAL elevation of the map (road height 0.18 .. 21.34 m), so cars,
## grid poses, recoveries, minimap and the AI racing line all follow the same
## surface the GLB collision uses.
##
## The public API is unchanged from the previous flat implementation: anything
## that consumed RioTrackData (AI driver, minimap, race manager, QA probes)
## keeps working without edits.

const SAMPLE_COUNT := 478
const SUBDIV := 1
const TRACK_LENGTH_M := 1433.35
## Mean road height. Kept only for legacy callers that still read a scalar
## "flat" reference; every per-point query below returns the true elevation.
const FLAT_Y := 5.4900
## Half road width for AI lanes: the package road is 8.25 m wide, minus half a car.
const LANE_LIMIT := 3.225
## Kerb line (asphalt edge) of the 8.25 m road, where the package puts its barriers.
const WALL_OFFSET := 4.1250
## Arc length of TRG_StartFinish in the package (the checkpoint gantry at the grandstands).
const START_PROGRESS := 1093.37
## Uniform datum shift applied to the whole package (see header): the race scene
## places `Rio_Track` at (0, MAP_Y_OFFSET, 0) and every sample below is already shifted.
const MAP_Y_OFFSET := 11.5
## LEGACY grid clearance, kept only so probes can reason about the old geometry.
## Round 4 (owner report: "the cars sit higher than the road"): this value was
## used as the spawn height, so every car started 0.62 m ABOVE the asphalt and
## then fell onto it during the countdown. Spawn/recovery poses now use
## RIDE_HEIGHT plus a real downward raycast onto whatever the car actually
## stands on (see grounded_pose()).
const SPAWN_CLEARANCE := 0.65
## Chassis origin height above the asphalt once the suspension rests.
## Measured on all six catalog cars: origin-road = -0.010 .. +0.014 m when the
## wheel contact is right on the surface, so 0.020 m is a 2 cm settle, invisible
## at speed but enough to guarantee wheel/road contact on the first frame.
const RIDE_HEIGHT := 0.0200

const _XYZ: Array[float] = [
	113.8140, 0.4040, 159.2610, 114.2650, 0.4040, 162.0610, 114.7480, 0.4040, 164.8610, 115.0980, 0.4040, 167.6610,
	115.3770, 0.4040, 170.4610, 115.5940, 0.4040, 173.2610, 115.7060, 0.4040, 176.0610, 115.5940, 0.4040, 178.8610,
	115.3460, 0.4040, 181.6610, 114.9370, 0.4040, 184.4610, 114.2930, 0.4040, 187.2610, 113.4110, 0.3970, 190.0610,
	112.2310, 0.3840, 192.8610, 110.8480, 0.3530, 195.6610, 109.1930, 0.3210, 198.4610, 107.3630, 0.2840, 201.2610,
	105.2840, 0.2400, 204.0610, 102.9610, 0.2060, 206.8610, 100.4050, 0.1800, 209.6610, 97.6060, 0.1840, 212.3680,
	94.8060, 0.2060, 214.9010, 92.0060, 0.2320, 217.1500, 89.2060, 0.3280, 219.2180, 86.4060, 0.4190, 221.0790,
	83.6060, 0.5500, 222.6480, 80.8060, 0.6940, 224.0190, 78.0060, 0.9000, 225.2040, 75.2060, 1.0900, 226.2280,
	72.4060, 1.2770, 227.1460, 69.6060, 1.5030, 227.9470, 66.8060, 1.7330, 228.6950, 64.0060, 1.9570, 229.3490,
	61.2060, 2.1800, 229.9830, 58.4060, 2.4020, 230.5350, 55.6060, 2.6230, 231.0610, 52.8060, 2.8360, 231.5870,
	50.0060, 3.0450, 232.0870, 47.2060, 3.2530, 232.5860, 44.4060, 3.4620, 233.0530, 41.6060, 3.6700, 233.5030,
	38.8060, 3.8790, 233.9030, 36.0060, 4.0810, 234.2640, 33.2060, 4.2680, 234.6040, 30.4060, 4.4540, 234.8040,
	27.6060, 4.6410, 235.0580, 24.8060, 4.8270, 235.1620, 22.0060, 5.0500, 235.2810, 19.2060, 5.3040, 235.3610,
	16.4060, 5.6030, 235.4610, 13.6060, 5.8770, 235.4920, 10.8060, 6.1350, 235.5610, 8.0060, 6.3880, 235.5610,
	5.2060, 6.6490, 235.6610, 2.4060, 6.9020, 235.6610, -0.3940, 7.1550, 235.6610, -3.1940, 7.4090, 235.6610,
	-5.9940, 7.6550, 235.5610, -8.7940, 7.9010, 235.4620, -11.5940, 8.1540, 235.4610, -14.3940, 8.4000, 235.3610,
	-17.1940, 8.6460, 235.2610, -19.9940, 8.8930, 235.1730, -22.7940, 9.1410, 235.0920, -25.5940, 9.3880, 235.0180,
	-28.3940, 9.6370, 234.9490, -31.1940, 9.9330, 234.8610, -33.9940, 10.2350, 234.7920, -36.7940, 10.5380, 234.7610,
	-39.5940, 10.8400, 234.7610, -42.3940, 11.1380, 234.7610, -45.1940, 11.4370, 234.7640, -47.9940, 11.7330, 234.9300,
	-50.7940, 12.0310, 234.9810, -53.5940, 12.3280, 235.1610, -56.3940, 12.6240, 235.3600, -59.1940, 12.9210, 235.5300,
	-61.9940, 13.2170, 235.7300, -64.7940, 13.5130, 235.9490, -67.5940, 13.8100, 236.1590, -70.3940, 14.1060, 236.3730,
	-73.1940, 14.4020, 236.5920, -75.9940, 14.6990, 236.7600, -78.7940, 14.9960, 236.8680, -81.5940, 15.2920, 237.0600,
	-84.3940, 15.5900, 237.1610, -87.1940, 15.8870, 237.3580, -89.9940, 16.1850, 237.5490, -92.7940, 16.4820, 237.7040,
	-95.5940, 16.7800, 237.8920, -98.3940, 17.0770, 238.1040, -101.1940, 17.3740, 238.3180, -103.9940, 17.6720, 238.5300,
	-106.7940, 17.9690, 238.6620, -109.5940, 18.2670, 238.7920, -112.3940, 18.5650, 238.9610, -115.1940, 18.8630, 239.0600,
	-117.9940, 19.1620, 239.1180, -120.7940, 19.4610, 239.0610, -123.5940, 19.7670, 238.9300, -126.3940, 20.0770, 238.7490,
	-129.1940, 20.3790, 238.3610, -131.9940, 20.6890, 237.7860, -134.7940, 20.9430, 236.8890, -137.5940, 21.1560, 235.5290,
	-140.3940, 21.2990, 233.3610, -142.7110, 21.3440, 230.5610, -144.3140, 21.3050, 227.7610, -145.5360, 21.2280, 224.9610,
	-146.7140, 21.1380, 222.1610, -147.8140, 21.0460, 219.3610, -148.9000, 20.9450, 216.5610, -149.8940, 20.8010, 213.7610,
	-150.7830, 20.6530, 210.9610, -151.5800, 20.5070, 208.1610, -152.2260, 20.3380, 205.3610, -152.7030, 20.1520, 202.5610,
	-152.9970, 19.9670, 199.7610, -153.1940, 19.8010, 196.9610, -153.0370, 19.5920, 194.1610, -152.7070, 19.4100, 191.3610,
	-152.0430, 19.2570, 188.5610, -150.9670, 19.0850, 185.7610, -149.4960, 18.8910, 182.9610, -147.6570, 18.7230, 180.1610,
	-145.4770, 18.5130, 177.3610, -142.7940, 18.3320, 174.5610, -139.9940, 18.1630, 172.0040, -137.1940, 18.0140, 169.9280,
	-134.3940, 17.9030, 168.1480, -131.5940, 17.8030, 166.7120, -128.7940, 17.7290, 165.5310, -125.9940, 17.6700, 164.6500,
	-123.1940, 17.6250, 163.9610, -120.3940, 17.5970, 163.3900, -117.5940, 17.5810, 162.9210, -114.7940, 17.5640, 162.5530,
	-111.9940, 17.5480, 162.2180, -109.1940, 17.5320, 161.9580, -106.3940, 17.5150, 161.6720, -103.5940, 17.4990, 161.4180,
	-100.7940, 17.4820, 161.1730, -97.9940, 17.4660, 160.9590, -95.1940, 17.4490, 160.6660, -92.3940, 17.4330, 160.3500,
	-89.5940, 17.4170, 160.0420, -86.7940, 17.4010, 159.6890, -83.9940, 17.3860, 159.3050, -81.1940, 17.3700, 159.0040,
	-78.3940, 17.3550, 158.7180, -75.5940, 17.3390, 158.4410, -72.7940, 17.3240, 158.1420, -69.9940, 17.3080, 157.8310,
	-67.1940, 17.2930, 157.5040, -64.3940, 17.2780, 157.1750, -61.5940, 17.2620, 156.7470, -58.7940, 17.2460, 156.2420,
	-55.9940, 17.2230, 155.6740, -53.1940, 17.1830, 154.9930, -50.3940, 17.1360, 154.1600, -47.5940, 17.0840, 153.1660,
	-44.7940, 17.0200, 151.9740, -41.9940, 16.9150, 150.5290, -39.1940, 16.8040, 148.8280, -36.3940, 16.6620, 146.9470,
	-33.5940, 16.4970, 144.9470, -30.7940, 16.3330, 142.8490, -27.9940, 16.1280, 140.4580, -25.4610, 15.8780, 137.6610,
	-23.7370, 15.6390, 134.8610, -22.7040, 15.4180, 132.0610, -22.1700, 15.1640, 129.2610, -21.9060, 14.9060, 126.4610,
	-21.8630, 14.6640, 123.6610, -22.0250, 14.4140, 120.8610, -22.3390, 14.1410, 118.0610, -22.8560, 13.9090, 115.2610,
	-23.5680, 13.6460, 112.4610, -24.5340, 13.3780, 109.6610, -25.7610, 13.1020, 106.8610, -27.3400, 12.8200, 104.0610,
	-29.3370, 12.5460, 101.2610, -31.6520, 12.2420, 98.4610, -34.2250, 11.9260, 95.6610, -36.9940, 11.6340, 92.8610,
	-39.7940, 11.3460, 90.1680, -42.5940, 11.0590, 87.5180, -45.3940, 10.8010, 85.0530, -48.1940, 10.6030, 82.9580,
	-50.9940, 10.4120, 81.0620, -53.7940, 10.2190, 79.2600, -56.5940, 10.0220, 77.3270, -59.3940, 9.8070, 75.0660,
	-62.0960, 9.5780, 72.3610, -64.3510, 9.3560, 69.5610, -66.3590, 9.1270, 66.7610, -68.1640, 8.9190, 63.9610,
	-69.8790, 8.7150, 61.1610, -71.5090, 8.5040, 58.3610, -73.0190, 8.2920, 55.5610, -74.5070, 8.0800, 52.7610,
	-75.8670, 7.8780, 49.9610, -77.1260, 7.6900, 47.1610, -78.3360, 7.5050, 44.3610, -79.3610, 7.3160, 41.5610,
	-80.2290, 7.1260, 38.7610, -80.9250, 6.9730, 35.9610, -81.3940, 6.8090, 33.1610, -81.7660, 6.6530, 30.3610,
	-82.0240, 6.4990, 27.5610, -82.2510, 6.3320, 24.7610, -82.4630, 6.1700, 21.9610, -82.6140, 6.0090, 19.1610,
	-82.8890, 5.8490, 16.3610, -83.1250, 5.6880, 13.5610, -83.3060, 5.5270, 10.7610, -83.4940, 5.3770, 7.9610,
	-83.5940, 5.2220, 5.1610, -83.5930, 5.0360, 2.3610, -83.4250, 4.8150, -0.4390, -83.1630, 4.6090, -3.2390,
	-82.7510, 4.3600, -6.0390, -82.2360, 4.0630, -8.8390, -81.6600, 3.7510, -11.6390, -81.0050, 3.4060, -14.4390,
	-80.3370, 3.0450, -17.2390, -79.5650, 2.6730, -20.0390, -78.7430, 2.3110, -22.8390, -77.7930, 1.9430, -25.6390,
	-76.7630, 1.6070, -28.4390, -75.5730, 1.2900, -31.2390, -74.2500, 0.9840, -34.0390, -72.6810, 0.7250, -36.8390,
	-70.7930, 0.5320, -39.6390, -68.2940, 0.3910, -42.4390, -65.4940, 0.3690, -45.0250, -62.6940, 0.3870, -47.2220,
	-59.8940, 0.4050, -49.2250, -57.0940, 0.4260, -51.1960, -54.2940, 0.4480, -53.2100, -51.4940, 0.4700, -55.3400,
	-48.6940, 0.5070, -57.7420, -46.0800, 0.5540, -60.5390, -44.0650, 0.5700, -63.3390, -42.4220, 0.5770, -66.1390,
	-40.9370, 0.5850, -68.9390, -39.6070, 0.5950, -71.7390, -38.4140, 0.6060, -74.5390, -37.3610, 0.6170, -77.3390,
	-36.4610, 0.6290, -80.1390, -35.6940, 0.6390, -82.9390, -35.0850, 0.6470, -85.7390, -34.6750, 0.6530, -88.5390,
	-34.4510, 0.6550, -91.3390, -34.3060, 0.6540, -94.1390, -34.5510, 0.6480, -96.9390, -34.8830, 0.6330, -99.7390,
	-35.5180, 0.6150, -102.5390, -36.4510, 0.5880, -105.3390, -37.6190, 0.5540, -108.1390, -38.9700, 0.5210, -110.9390,
	-40.5340, 0.4810, -113.7390, -42.2920, 0.4400, -116.5390, -44.1670, 0.3970, -119.3390, -46.2810, 0.3560, -122.1390,
	-48.5360, 0.3150, -124.9390, -50.9750, 0.2790, -127.7390, -53.6940, 0.2430, -130.5390, -56.4940, 0.2150, -133.1940,
	-59.2940, 0.2000, -135.2250, -62.0940, 0.1930, -136.7880, -64.8940, 0.1970, -138.0370, -67.6940, 0.2000, -139.1090,
	-70.4940, 0.2030, -140.0600, -73.2940, 0.2070, -140.9720, -76.0940, 0.2100, -141.8820, -78.8940, 0.2130, -142.8720,
	-81.6940, 0.2170, -144.0120, -84.4940, 0.2290, -145.3860, -87.2940, 0.2470, -147.2730, -89.9950, 0.2770, -149.8390,
	-92.5250, 0.3150, -152.6390, -94.5350, 0.3630, -155.4390, -96.2780, 0.4030, -158.2390, -97.6930, 0.4490, -161.0390,
	-98.8470, 0.4880, -163.8390, -99.7520, 0.5220, -166.6390, -100.4880, 0.5480, -169.4390, -100.9880, 0.5700, -172.2390,
	-101.3500, 0.5800, -175.0390, -101.5910, 0.5850, -177.8390, -101.6940, 0.5860, -180.6390, -101.6370, 0.5850, -183.4390,
	-101.4140, 0.5810, -186.2390, -101.1340, 0.5760, -189.0390, -100.6630, 0.5700, -191.8390, -99.9800, 0.5650, -194.6390,
	-99.0530, 0.5600, -197.4390, -97.8190, 0.5580, -200.2390, -96.1210, 0.5590, -203.0390, -93.7930, 0.5660, -205.8390,
	-90.9940, 0.5750, -208.5100, -88.1940, 0.5850, -210.6960, -85.3940, 0.5950, -212.5710, -82.5940, 0.6050, -214.2520,
	-79.7940, 0.6140, -215.7270, -76.9940, 0.6220, -217.1120, -74.1940, 0.6290, -218.3370, -71.3940, 0.6350, -219.4450,
	-68.5940, 0.6400, -220.4820, -65.7940, 0.6450, -221.3960, -62.9940, 0.6490, -222.2010, -60.1940, 0.6520, -222.8820,
	-57.3940, 0.6540, -223.4760, -54.5940, 0.6540, -223.9470, -51.7940, 0.6470, -224.3110, -48.9940, 0.6410, -224.6450,
	-46.1940, 0.6340, -224.9360, -43.3940, 0.6270, -225.1360, -40.5940, 0.6210, -225.3320, -37.7940, 0.6140, -225.4390,
	-34.9940, 0.6070, -225.5390, -32.1940, 0.6000, -225.6390, -29.3940, 0.5940, -225.6390, -26.5940, 0.5870, -225.6390,
	-23.7940, 0.5800, -225.7390, -20.9940, 0.5720, -225.7390, -18.1940, 0.5640, -225.7390, -15.3940, 0.5570, -225.8360,
	-12.5940, 0.5490, -225.8390, -9.7940, 0.5410, -225.8390, -6.9940, 0.5340, -225.8390, -4.1940, 0.5260, -225.7390,
	-1.3940, 0.5110, -225.6320, 1.4060, 0.4930, -225.4280, 4.2060, 0.4750, -225.1470, 7.0060, 0.4560, -224.7400,
	9.8060, 0.4400, -224.2280, 12.6060, 0.4250, -223.5760, 15.4060, 0.4120, -222.7390, 18.2060, 0.4020, -221.7040,
	21.0060, 0.3950, -220.4520, 23.8060, 0.3940, -219.0110, 26.6060, 0.3930, -217.4180, 29.4060, 0.3920, -215.6720,
	32.2060, 0.3910, -213.7530, 35.0060, 0.3890, -211.6510, 37.8060, 0.3900, -209.3810, 40.6060, 0.3920, -206.9320,
	43.4050, 0.3950, -204.2390, 45.9870, 0.3980, -201.4390, 48.3060, 0.4010, -198.6390, 50.3730, 0.4030, -195.8390,
	52.1770, 0.4040, -193.0390, 53.6310, 0.4040, -190.2390, 54.8350, 0.4040, -187.4390, 55.8120, 0.4040, -184.6390,
	56.6030, 0.4040, -181.8390, 57.2190, 0.4040, -179.0390, 57.7260, 0.4040, -176.2390, 58.1140, 0.4040, -173.4390,
	58.4170, 0.4040, -170.6390, 58.7050, 0.4040, -167.8390, 58.8750, 0.4040, -165.0390, 59.0750, 0.4040, -162.2390,
	59.2050, 0.4040, -159.4390, 59.3070, 0.4040, -156.6390, 59.4750, 0.4040, -153.8390, 59.6060, 0.4040, -151.0390,
	59.6260, 0.4040, -148.2390, 59.7060, 0.4040, -145.4390, 59.7860, 0.4040, -142.6390, 59.7060, 0.4040, -139.8390,
	59.6070, 0.4040, -137.0390, 59.5490, 0.4040, -134.2390, 59.3860, 0.4040, -131.4390, 59.1990, 0.4040, -128.6390,
	59.0060, 0.4040, -125.8390, 58.8090, 0.4040, -123.0390, 58.6180, 0.4040, -120.2390, 58.5030, 0.4040, -117.4390,
	58.3630, 0.4040, -114.6390, 58.2060, 0.4030, -111.8390, 58.1060, 0.4030, -109.0390, 58.0180, 0.4030, -106.2390,
	58.0060, 0.4030, -103.4390, 58.0060, 0.4030, -100.6390, 58.0060, 0.4030, -97.8390, 58.1060, 0.4030, -95.0390,
	58.1990, 0.4030, -92.2390, 58.2060, 0.4030, -89.4390, 58.3060, 0.4030, -86.6390, 58.4050, 0.4030, -83.8390,
	58.4260, 0.4030, -81.0390, 58.5070, 0.4030, -78.2390, 58.6090, 0.4040, -75.4390, 58.7630, 0.4040, -72.6390,
	58.9060, 0.4040, -69.8390, 59.0370, 0.4040, -67.0390, 59.2050, 0.4040, -64.2390, 59.3090, 0.4040, -61.4390,
	59.4990, 0.4040, -58.6390, 59.6750, 0.4040, -55.8390, 59.9000, 0.4040, -53.0390, 60.1120, 0.4040, -50.2390,
	60.3370, 0.4040, -47.4390, 60.5860, 0.4040, -44.6390, 60.8490, 0.4040, -41.8390, 61.1630, 0.4040, -39.0390,
	61.4870, 0.4040, -36.2390, 61.7970, 0.4040, -33.4390, 62.1480, 0.4040, -30.6390, 62.5630, 0.4040, -27.8390,
	62.9780, 0.4040, -25.0390, 63.3920, 0.4040, -22.2390, 63.8140, 0.4040, -19.4390, 64.2640, 0.4040, -16.6390,
	64.7630, 0.4040, -13.8390, 65.2800, 0.4040, -11.0390, 65.7980, 0.4040, -8.2390, 66.3320, 0.4040, -5.4390,
	66.8660, 0.4040, -2.6390, 67.4060, 0.4040, 0.1610, 67.9840, 0.4040, 2.9610, 68.5720, 0.4040, 5.7610,
	69.1940, 0.4040, 8.5610, 69.8270, 0.4040, 11.3610, 70.4720, 0.4040, 14.1610, 71.1190, 0.4040, 16.9610,
	71.7930, 0.4040, 19.7610, 72.4490, 0.4040, 22.5610, 73.1400, 0.4040, 25.3610, 73.8190, 0.4040, 28.1610,
	74.5190, 0.4040, 30.9610, 75.2430, 0.4040, 33.7610, 75.9900, 0.4040, 36.5610, 76.7640, 0.4040, 39.3610,
	77.5630, 0.4040, 42.1610, 78.3630, 0.4040, 44.9610, 79.1790, 0.4040, 47.7610, 80.0200, 0.4040, 50.5610,
	80.8790, 0.4040, 53.3610, 81.7730, 0.4040, 56.1610, 82.7060, 0.4040, 58.9610, 83.6390, 0.4040, 61.7610,
	84.5730, 0.4040, 64.5610, 85.5390, 0.4040, 67.3610, 86.5060, 0.4040, 70.1610, 87.4730, 0.4040, 72.9610,
	88.4390, 0.4040, 75.7610, 89.4120, 0.4040, 78.5610, 90.4050, 0.4040, 81.3610, 91.3760, 0.4040, 84.1610,
	92.3710, 0.4040, 86.9610, 93.3390, 0.4040, 89.7610, 94.3120, 0.4040, 92.5610, 95.2730, 0.4040, 95.3610,
	96.2060, 0.4040, 98.1610, 97.1060, 0.4040, 100.9610, 98.0390, 0.4040, 103.7610, 98.9730, 0.4040, 106.5610,
	99.9250, 0.4040, 109.3610, 100.8870, 0.4040, 112.1610, 101.8490, 0.4040, 114.9610, 102.8360, 0.4040, 117.7610,
	103.8060, 0.4040, 120.5610, 104.7870, 0.4040, 123.3610, 105.7390, 0.4040, 126.1610, 106.6380, 0.4040, 128.9610,
	107.5390, 0.4040, 131.7610, 108.3950, 0.4040, 134.5610, 109.1680, 0.4040, 137.3610, 109.8930, 0.4040, 140.1610,
	110.5260, 0.4040, 142.9610, 111.1270, 0.4040, 145.7610, 111.7060, 0.4040, 148.5610, 112.2660, 0.4040, 151.3610,
	112.8260, 0.4040, 154.1610, 113.3860, 0.4040, 156.9610,
]

static var _dense: PackedVector3Array = PackedVector3Array()
static var _dense_cum: Array[float] = []
static var _seg_tangent: Array[Vector3] = []
static var _seg_right: Array[Vector3] = []
static var _seg_len: Array[float] = []
static var _point_curvature: Array[float] = []
static var _length := 0.0


static func _ensure() -> void:
	if not _dense.is_empty():
		return
	var dense: Array[Vector3] = []
	for i in range(SAMPLE_COUNT):
		dense.append(Vector3(_XYZ[i * 3], _XYZ[i * 3 + 1], _XYZ[i * 3 + 2]))
	_dense = PackedVector3Array(dense)
	var n := _dense.size()
	_dense_cum = [0.0]
	_seg_tangent.clear()
	_seg_right.clear()
	_seg_len.clear()
	var total := 0.0
	for i in range(n):
		var a := _dense[i]
		var b := _dense[(i + 1) % n]
		var d := b - a
		d.y = 0.0
		var l := d.length()
		total += l
		_seg_len.append(l)
		_dense_cum.append(total)
		var t := d / maxf(l, 0.0001)
		_seg_tangent.append(t)
		_seg_right.append(t.cross(Vector3.UP).normalized())
	_length = total
	_point_curvature.clear()
	for i in range(n):
		var t0 := _seg_tangent[(i - 1 + n) % n]
		var t1 := _seg_tangent[i]
		var ang := acos(clampf(t0.dot(t1), -1.0, 1.0))
		var avg_len := maxf((_seg_len[(i - 1 + n) % n] + _seg_len[i]) * 0.5, 0.001)
		_point_curvature.append(ang / avg_len)


static func centreline_points() -> PackedVector3Array:
	_ensure()
	return _dense


static func dense_points() -> PackedVector3Array:
	_ensure()
	return _dense


static func dense_rights() -> Array:
	_ensure()
	return _seg_right


static func track_length() -> float:
	_ensure()
	return _length


static func wrap_progress(p: float) -> float:
	_ensure()
	if _length <= 0.0:
		return 0.0
	var w := fmod(p, _length)
	return w + _length if w < 0.0 else w


static func progress_delta(from_p: float, to_p: float) -> float:
	_ensure()
	var d := wrap_progress(to_p - from_p)
	if d > _length * 0.5:
		d -= _length
	return d


static func _segment_at(p: float) -> int:
	_ensure()
	var w := wrap_progress(p)
	var lo := 0
	var hi := _dense_cum.size() - 2
	while lo < hi:
		var mid := (lo + hi + 1) / 2
		if _dense_cum[mid] <= w:
			lo = mid
		else:
			hi = mid - 1
	return lo


## Centreline sample at an arc length. `point` carries the REAL road elevation.
static func point_at(progress: float) -> Dictionary:
	_ensure()
	var w := wrap_progress(progress)
	var i := _segment_at(w)
	var seg_len := maxf(_seg_len[i], 0.0001)
	var t := clampf((w - _dense_cum[i]) / seg_len, 0.0, 1.0)
	var a := _dense[i]
	var b := _dense[(i + 1) % _dense.size()]
	return {"point": a.lerp(b, t), "tangent": _seg_tangent[i], "right": _seg_right[i], "segment": i, "seg_t": t}


static func ground_y_at(progress: float) -> float:
	return float(point_at(progress)["point"].y)


## Nearest centreline projection. Distances are measured in plan (X/Z) so the
## elevation never biases the lateral offset; the returned point keeps its y.
static func nearest_on_track(pos: Vector3, hint_progress: float = NAN) -> Dictionary:
	_ensure()
	var n := _dense.size()
	var best_i := 0
	var best_t := 0.0
	var best_d2 := INF
	for i in range(n):
		var a := _dense[i]
		var b := _dense[(i + 1) % n]
		var ab := b - a
		ab.y = 0.0
		var denom := maxf(ab.length_squared(), 0.0001)
		var tt := clampf((pos - a).dot(ab) / denom, 0.0, 1.0)
		var c := a.lerp(b, tt)
		var d := pos - c
		d.y = 0.0
		var d2 := d.length_squared()
		if d2 < best_d2:
			best_d2 = d2
			best_i = i
			best_t = tt
	var prog := _dense_cum[best_i] + best_t * _seg_len[best_i]
	if not is_nan(hint_progress):
		prog = hint_progress + progress_delta(hint_progress, prog)
	var a2 := _dense[best_i]
	var b2 := _dense[(best_i + 1) % n]
	var closest := a2.lerp(b2, best_t)
	var right := _seg_right[best_i]
	var lateral := (pos - closest).dot(right)
	return {"progress": prog, "lateral": lateral, "point": closest, "tangent": _seg_tangent[best_i], "right": right, "distance": sqrt(best_d2), "segment": best_i}


## Grid/recovery pose at a progress + lateral offset, facing along the track.
## Vehicle forward is +Z (VehicleBody3D convention); local +X is the vehicle's left.
## The origin sits RIDE_HEIGHT above the sampled centreline, i.e. the cars rest ON
## the road instead of hovering 0.62 m over it. grounded_pose() refines this with a
## real raycast whenever a physics world is available (slopes, lateral offsets and
## the 2-3 cm centreline/asphalt offset all come out exact).
static func pose_at(progress: float, lateral: float) -> Transform3D:
	var d := point_at(progress)
	var origin: Vector3 = d["point"] + (d["right"] as Vector3) * lateral
	origin.y = float(d["point"].y) + RIDE_HEIGHT
	var forward: Vector3 = d["tangent"]
	var left := Vector3.UP.cross(forward).normalized()
	var basis := Basis(left, Vector3.UP, forward)
	return Transform3D(basis.orthonormalized(), origin)


## Grid/recovery pose whose height is measured from the surface the car will
## actually stand on. `world` may be null (headless/unit use) and `exclude` must
## carry the car's own RID so the ray does not hit the body being placed.
## Falls back to pose_at() when the ray misses or hits something implausible.
static func grounded_pose(world: World3D, progress: float, lateral: float, exclude: Array = []) -> Transform3D:
	var pose := pose_at(progress, lateral)
	if world == null:
		return pose
	var from := pose.origin + Vector3.UP * 2.5
	var to := pose.origin - Vector3.UP * 6.0
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	var rids: Array[RID] = []
	for e in exclude:
		if e is RID:
			rids.append(e as RID)
		elif e is CollisionObject3D:
			rids.append((e as CollisionObject3D).get_rid())
	q.exclude = rids
	var hit: Dictionary = world.direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return pose
	var y := float((hit["position"] as Vector3).y)
	var centre := float(point_at(progress)["point"].y)
	if absf(y - centre) > 3.0:
		return pose
	pose.origin.y = y + RIDE_HEIGHT
	return pose


## Road height at a progress (legacy signature; the map has no camber profile).
static func profile_y_at(progress: float, _lateral: float) -> float:
	return ground_y_at(progress)


static func curvature_at(progress: float) -> float:
	_ensure()
	var i := _segment_at(progress)
	return _point_curvature[i]


static func target_speed_at(progress: float, v_max: float, lateral_accel: float = 9.0) -> float:
	_ensure()
	var best := v_max
	var dist := 0.0
	var i := _segment_at(progress)
	for k in range(24):
		var idx := (i + k) % _dense.size()
		var curv := maxf(_point_curvature[idx], 0.0001)
		var v_curve := minf(v_max, sqrt(lateral_accel / curv))
		var cand := sqrt(v_curve * v_curve + 2.0 * 5.5 * dist)
		best = minf(best, cand)
		dist += _seg_len[idx]
		if dist > 80.0:
			break
	return clampf(best, 6.5, v_max)


## Steepest climb/descent of the sampled centreline, useful for AI diagnostics.
static func max_slope_deg() -> float:
	var worst := 0.0
	for i in range(SAMPLE_COUNT):
		var a := Vector3(_XYZ[i * 3], _XYZ[i * 3 + 1], _XYZ[i * 3 + 2])
		var j := (i + 1) % SAMPLE_COUNT
		var b := Vector3(_XYZ[j * 3], _XYZ[j * 3 + 1], _XYZ[j * 3 + 2])
		var run := Vector2(b.x - a.x, b.z - a.z).length()
		var slope := absf(b.y - a.y) / maxf(run, 0.0001)
		worst = maxf(worst, slope)
	return rad_to_deg(atan(worst))
