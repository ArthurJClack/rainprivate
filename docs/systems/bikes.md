# Motorcycles, scooters and bicycles (2.13)

19 of them: supersport, naked, cruiser, adventure, dirt, trials, supermoto, cafe racer, scooter, moped, electric, police; road, mountain, full
suspension, BMX, cargo e-bike, fixie and an e-scooter. They are cars to everything that doesn't care (rows, locks, theft, traffic, the network, the save).

- `data/bikes.json`: one row each, from mass, wheelbase and power to where the pegs are. A new bike is a row at the end, a row in `data/car_sounds.json` and
  one in `data/security.json`. `Models.ids()` lists cars only, `Models.bikes()` these; `Models.bike(id)`, `Models.pedal(id)` ask. Model numbers start at 100.
- **Physics**: `src/vehicles/bike/bike.gd` extends `car.gd`. The four wheels stand in pairs on the center line, each axle one tire cut in two, so the
  compiled tire and drivetrain core runs unchanged (`spec.gd` turns a row into a car's numbers). Forces go in at the contact points and nothing holds it up:
  - The stick asks for a lean. The bars turn the other way for a moment (countersteer), the bike falls into the turn, and the bend holds it there.
    Under 2 m/s feet do it. `stick_for(bend)` is for pilots.
  - Brake is the front, handbrake the rear. `reach` (-1 back .. 1 over the bars) moves the rider: wheelies, stoppies, more grip where the weight is.
  - Slam the gas shut in a slide and the rear bites (`_bite`) and throws the bike up: a highside. Easing off brings it back.
  - `forgive` in the row and the arcade / sim setting say how much is caught: brakes ease off in a bend, a wheelie stays under the point of no return.
  - Bicycles are pushed by legs (`_push`): watts, a cog, cadence. The clutch button stands on the pedals and uses `legs` up. Hop: BMX, mountain, road, trials.
  - Springs are set for a bike with a rider, so without one they count less (`_soft`), or a 9 kg bike jumps off its stand.
- **Coming off**: `threw(why)` low, high, over, back, hit. `cars.came_off` on the host, a guest's claim is checked for seat and speed. `combat.came_off` hurts by speed
  (`data/anim/reactions.json`, `off`), the head less with a helmet on. The bike slides on and lies there until someone picks it up (`E`/`F` at it, PICK IT UP).
- **Helmets** go on by themselves when one is worn or in the closet slot (`identity._mount`). Riders in the traffic wear them too.
- **Locks**: motorcycles have ignitions, some a fork lock or a disc lock (the clamp's bit), bicycles a cable lock or nothing. No doors, no windows, no plates on what is pedaled.
- **Traffic** has scooters and motorcycles. They lean by numbers (`Row.tilt`), a hit knocks the rider off (`cars.knock_over`), and cars keep right when someone comes between the lanes (`_splits`).
- **Looks**: `src/view/bike_mesh.gd` builds each from its row, `bike_view.gd` moves forks, arm, wheels and cranks; far ones are one mesh with or without a rider.
  The rider's hands and feet follow the bars and pegs (`person.gd _astride`). Riders have no visible face, like everyone.

**Online**: as cars. Whoever rides runs it, others see it one step behind; lean and wheelies are in its rotation.

**Test**: `python tools/run_tests.py bike` (parts: `-- only rows lean front high stop wheelie anyone pedal parked ride hit traffic guest`). Pictures: `bikes.tscn`, `riding.tscn`.

**Not yet**: bicycles in the traffic, riders filtering through queues, dents on bikes, loads strapped on top, quads and snowmobiles (4.12).
