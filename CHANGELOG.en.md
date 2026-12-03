# Changelog

All notable changes to **Car Driving World** (project "Endlose Welt"). The German version is
[CHANGELOG.md](CHANGELOG.md); the versions before 1.0 are a rough summary of the Git history.

## 1.2.0 – 2026-12-01

### New
- **Five new cars**: Porsche 911 GT3 (992), 911 Turbo S (992) and 718 Boxster GTS under the new brand Porsche, plus
  the BMW M2 G87 with the ADRO carbon body kit and the BMW M3 E46. With real specs, their own engine sound (flat-six and
  flat-four boxers for the Porsche, rear and mid engines sound closer in the cockpit), cockpit, steering wheel and an
  instrument cluster in the style of the car.
- **Drive the Boxster open**: I folds the soft top away (up to 50 km/h). With the top open you hear more engine and
  wind, and rain falls into the car.
- **Hot-air balloons** over the valleys on clear mornings, their burners glow and roar. **Gliders** circle over the
  ridges on sunny afternoons, sometimes a tow plane pulls one up.
- **Route suggestions** in the map (M): panorama loop, lakes loop, village tour, tunnel tour, motorway stage and, in
  the evening, to the sunset, with length, duration and what comes along the way. The navigation leads through every
  stop and shows a summary at the end.
- **New world**: roll the dice for another world in the pause menu or type in its number. Every world has its own
  progress; the default world 1337 stays as it is.

### Improved
- The HUD shows the glass speedometer again; the cockpit instrument cluster keeps the style of the car.
- Custom cars that already exist in the garage (same Sketchfab model) no longer appear twice.
- Roads: crossings over tunnels and right at tunnel portals have enough clearance, and a 3 m step in a motorway is
  gone (the north–south motorway now goes over the bridge there).

## 1.1.0 – 2026-11-26

### New
- **Custom cars**: put GLB files into the "Eigene Autos" folder (Pause menu > Custom cars opens it). The game
  detects size, direction, wheels, paint, glass and lights by itself; they appear in the garage under "Custom
  cars", where you can change power, weight and drive.
- **Controllers** (Xbox, PlayStation, Switch Pro): analog steering, throttle and brake on the triggers, look around
  with the right stick, vibration for collisions, curbs, ABS and the rev limiter. All menus work with a controller,
  the bindings can be changed and the key hints show controller symbols.
- **English version** with a language switch (follows the system language on first start) and navigation voice.
- **Save game**: when you quit and every 3 minutes the game saves where you are (place, car, paint, time,
  weather, season). New in the pause menu: "Restart at the starting point".
- **Wipers with rain sensor** in the cockpit and first-person view: interval, stage 1 and 2, also in snow. The wipers
  of the car models move from the outside too.
- **Speedometer in the style of the car** (HUD and instrument cluster): E30 round with orange light, M2 and M3
  analog, M5 analog with a display, M4 CSL digital, the Mercedes in the AMG style of their time. Can be changed under
  Settings > Game.
- **Burnout**: brake and throttle at a standstill, the rear wheels spin, with smoke, squeal and a rubber mark that
  stays (rear-wheel drive, M5 in 2WD mode).
- **Traffic reacts to you**: honking when you cut someone off, a brake tap when you tailgate, flashing lights when
  you dawdle in the left lane, moving over on the motorway, honking when you wait too long at a junction. Rare and
  depending on the type of driver.
- **Pools of light under street lamps** in villages, at rest areas, dams and bridges, brighter when wet.
- **Nature**: meadow flowers depending on the season (dandelions, poppies, daisies), in groups and along the road.
  Leaves fall from the trees in autumn, petals and pollen fly in spring, chimneys smoke in winter. Rockfall nets on
  the rock walls of mountain pass roads.

### Improved
- No more hang while loading (the bar sometimes stopped at 40 %); starting usually takes 3–6 seconds, and the
  graphics preparation is shown in the bar.
- First-person view: the mirrors are blurred glass without a camera image (saves performance); the cockpit view
  stays as before.
- "Chill mode" is now called **Autopilot**.
- All save files have a version number; files from 1.0 are carried over, damaged ones are backed up and replaced
  without crashing.
- No more grass strip inside tunnels, new loading screen pictures.
- **Sound inside and outside**: in the cockpit the engine sounds muffled, with tyre roll and gearbox whine; with an
  open window the sound is in between. Fixed: with an open window the engine echoed everywhere as if in a tunnel.
- **Distant view** with haze in layers: every mountain range further back gets lighter and bluer.
- **Grass** reaches further (110 m, 150 m on Ultra), is denser up close and thins out smoothly.
- Deep road cuts in the mountains are now rock instead of meadow.

## 1.0.0 – 2026-11-17

### New
- **Loading screen** with changing pictures from the game, the real loading progress (roads, terrain, distant
  view, car) and tips about keys and features.
- **Soft animations** in the pause menu, garage, map, photo mode and HUD; notifications stack without overlapping.
- **Key hints**: when you stop, at rest areas, viewpoints and on the dyno the right keys appear at the bottom of the
  screen (can be switched off under Settings > Game).
- **Cockpit and first-person view** (Tab) with a turning steering wheel, instrument cluster and rear-view mirrors.
- **Rewind** (hold Backspace, up to 10 seconds, traffic included) and a **2WD mode** for the M5 (U).
- **Right of way at junctions**: signs, stop lines, AI cars wait; traffic follows the time of day with rush hours
  and queues.
- **Long tunnels** with emergency call niches, escape route signs, jet fans, breakdown bays and a name at the portal.
- **Trees in three levels of detail** with soft transitions, groves, clearings, reeds and stones along the shores.
- Raindrops, snow and ice on the car, a soft shadow under every car.
- Indicators in the lamp glass, a welcome light when the engine starts, headlights with a cut-off line.
- A **"What's new"** window after every update, the version number in the pause menu.

### Improved
- Camera on a spring, the body pitches and rolls, crashes with sparks and scraping.
- Engine sound at 48 kHz with a limiter, quieter during announcements, reverb that matches the surroundings.
- Crests and dips are rounded off: even at 250 km/h the car no longer takes off.
- Rock without visible repetition, grass along the verge, tyre tracks and patches in the asphalt.
- Fewer stutters while streaming the world, shaders are prepared while the game loads.

## 0.9 – 2026-11-05 to 11-13

- New garage cars: BMW M4 CSL, Mercedes SL 65 AMG and C 63 AMG Black Series.
- Traffic with real models, rest areas with a petrol station, car and lorry parking.
- Speed limits with signs, adaptive cruise control, races by flashing the headlights.
- Windows down, number plates, puddles, autumn leaves.
- Workshop with a dyno.
- Dams with reservoirs, waterfalls, arch and suspension bridges, life at the lakes.
- Moon phases, shooting stars, light pollution.
- Explorer map with fog and a collection of places, autopilot with a cinematic camera (called "Chill-Modus" until
  1.0).
- Mac app "Car Driving World" with its own icon and splash screen, README in English.
- Automatic test drive and world checker; many road and tunnel bugs fixed, reset to safe spots.

## 0.8 – 2026-10-23 to 10-27

- Weather and seasons: rain with reflections, valley fog, snow, thunderstorms, autumn and winter.
- Tunnels with lights, portals, reverb and eye adaptation.
- Glass HUD, new garage in the world.
- Motorways without a speed limit, with junctions and rest areas.
- Viewpoints and photo mode, pops and bangs with flames, turbo with blow-off valve.
- Rainbow, cloud shadows, northern lights.
- Grip levels, calmer steering, indicators, hazard lights and horn.

## 0.7 – 2026-10-23: Garage and navigation

- Five cars with their own driving values, garage with a showroom.
- Minimap with navigation, full map (M) with route and turn directions.

## 0.6 – 2026-10-27: Villages and traffic

- Villages with houses, gardens, street lamps and town signs.
- AI traffic on country roads and motorways.

## 0.5 – 2026-10-27: Menu and settings

- Pause menu, settings with five tabs, quality presets from Low to Ultra, remappable keys.

## 0.4 – 2026-10-23: BMW M2

- BMW M2 Competition with a torque curve, 7-speed automatic, lights, tyre marks, smoke and engine sound.

## 0.3 – 2026-10-22 to 10-23: Water and nature

- Rivers, lakes, water shader and bridges.
- Forests, bushes, rocks and grass.

## 0.2 – 2026-10-21 to 10-23: Sky and roads

- Sky, day and night, light, fog and shadows.
- Procedural road network with hairpin bends, junctions, embankments and crash barriers.

## 0.1 – 2026-10-21: Basics

- Car with driving physics, chase camera and speedometer.
- Endless procedural terrain with a horizon ring (same seed, same world).
