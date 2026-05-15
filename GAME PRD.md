### **Game Overview**

A top-down 2D roguelite survival base-builder. The game splits into two phases: daylight gathering/base management and night-time horde defense.

### **Core Mechanics**

* **Movement & Combat:** Top-down view. 8-way WASD movement. Weapons fire automatically in the direction of the mouse cursor.  
* **Inventory & Gathering:** Click resource nodes (trees, rocks, chests, herbs) to gather. Backpacks are upgradeable to Tier 3 (25 slots, 64 items per stack).  
* **Building System:** Grid-based placement. The central tent acts as the core. Upgrading the tent with wood and metal expands the buildable radius. Available structures include fences, gates, barbed wire, and spikes.  
* **Consumables:** Bandages are crafted from gathered herbs to restore health.  
* **Day/Night Cycle:** Day is safe for map exploration. At nightfall, the player is instantly teleported back to the tent. Melee monsters spawn and calculate the shortest path to the player, attacking walls if the path is blocked.

### **Progression System**

* **Experience:** Surviving a night wave grants XP.  
* **Leveling:** Leveling up pauses the game and presents 3 randomized upgrade cards.  
* **Upgrade Categories:**  
  * Offense: Extra projectiles, damage multipliers, attack speed.  
  * Defense: Max HP boosts, movement speed, damage reduction.  
  * Utility: Gathering speed, pickup radius.

### **Exploration & Minibosses**

* **Map Structure:** Fixed boundaries with randomized daily spawn locations for resource nodes.  
* **Caves:** Four fixed cave entrances (North, South, East, West). Entering locks the door behind the player and pauses the main map timer.  
* **Miniboss Encounters:** Interacting with the relic altar in the center of the cave spawns a miniboss.  
* **Victory:** Defeating the miniboss grants a Relic and an instant level-up. The player exits, and the game clock skips to the next morning.  
* **Death Penalty:** Dying to a miniboss drops 50% of carried materials outside the cave. The player respawns at the tent with a 15% Max HP debuff (clears after surviving one night). The clock skips directly to sunset. The miniboss resets to 100% health.

### **Endgame (Warlock Boss)**

* **Trigger:** Find the randomized main-map altar and place all 4 Relics. A UI warning triggers for the coming night.  
* **Phase 1 (Base Siege):** The Warlock spawns after the first night wave. It acts as a siege unit, destroying base defenses alongside the regular melee horde.  
* **Phase 2 (Arena Duel):** When Phase 1 HP reaches zero, the player is teleported to an isolated arena room. The Warlock uses bullet-hell projectile patterns and telegraphed AoE attacks.  
* **Cover System:** Four indestructible pillars are in the arena. Standing behind them blocks the AoE line-of-sight.  
* **Win State:** Defeating Phase 2 triggers the victory screen and ends the run.

### **Technical Architecture (Godot 4\)**

* **Camera:** Camera2D attached to the player node.  
* **Pathfinding:** Enemies use standard navigation meshes, switching between "chase player" and "destroy obstacle" states.  
* **Performance:** Object pooling handles bullet-hell projectiles to maintain frame rates.  
* **Scene Management:** Boss arenas and caves are loaded as separate scenes to unload main map data and freeze the day/night Timer node.  
* **AoE Calculation:** RayCast2D from the boss to the player checks for collision with pillar StaticBody2D nodes to negate damage.