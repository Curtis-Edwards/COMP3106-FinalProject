# Adaptive AI Tank Game

## Overview

This project is a top-down tank combat game featuring a human-controlled tank competing against an AI-controlled opponent. Inspired by the tank battles in *Wii Play (2006)*, the game focuses on developing an AI opponent capable of predicting player behaviour, adapting its strategies, and responding dynamically to the game environment.

The primary objective of the project is to demonstrate the application of artificial intelligence techniques in a real-time, adversarial game environment. Rather than relying on a fixed set of behaviours, the AI combines probabilistic movement prediction, predictive aiming, tactical decision-making, and adaptive learning to improve its effectiveness across successive rounds.

The game consists of multiple rounds, with the first tank to reach the configured score winning the match. Each round takes place on a randomly selected stage containing walls and obstacles that influence movement and projectile trajectories.

## AI Implementation

The enemy AI is composed of several interconnected systems, each addressing a different aspect of decision-making.

### 1. Markov Movement Model

A Markov movement model is used to learn and predict the player's movement patterns.

Player movement is continuously sampled and categorized into nine possible states: eight directional movement states and a stationary state. The model records transitions between consecutive movement states and uses these observations to calculate transition probabilities.

These probabilities are used to predict the player's most likely future movement. The model also supports multi-step predictions, allowing the AI to estimate the player's expected displacement over a specified time horizon.

Laplace smoothing is applied to transition probabilities to account for movement transitions that have not yet been observed.

The model is trained using movement samples collected throughout each completed round. As additional rounds are played, its predictions reflect the player's accumulated movement history.

### 2. Predictive Aiming

The AI uses predictive aiming to improve its ability to hit a moving target.

Rather than simply aiming at the player's current position, the system estimates their future position using two sources of information:

- **Current velocity:** Projects the player's existing movement forward over the prediction interval.
- **Markov prediction:** Estimates future displacement using the learned movement transition probabilities.

These predictions are combined using a confidence-based weighting system. When the Markov model has more reliable movement predictions, its influence increases. Otherwise, the player's current velocity has greater influence.

This allows the AI to anticipate movement instead of consistently firing at positions the player has already left.

### 3. Adaptive Player Behaviour Analysis

The adaptive AI analyzes player behaviour to determine which strategies are likely to be effective against them.

At the end of each round, the system evaluates several behavioural characteristics:

- **Aggressiveness:** The proportion of time the player spends moving toward the enemy.
- **Defensiveness:** The proportion of time the player spends moving away from the enemy.
- **Movement Predictability:** Calculated using normalized transition entropy to measure the consistency of the player's movement patterns.
- **Shooting Frequency:** The player's firing frequency relative to a predefined maximum.
- **Shooting Accuracy:** The proportion of fired missiles that successfully hit the enemy.

These measurements are combined into a cumulative behavioural profile. An exponential moving average allows the profile to incorporate new observations without discarding previously collected information.

The profile is subsequently used to classify the player into a behavioural context, such as aggressive, defensive, predictable, or unpredictable.

### 4. Adaptive Decision-Making

The adaptive decision-making system uses the player's behavioural profile to adjust the priorities of different AI strategies.

Movement and shooting decisions are handled independently, with separate sets of strategy weights and learned effectiveness estimates.

**Movement strategies:**

| Strategy | Objective |
|---|---|
| Aggression | Approach the player and reduce the distance between tanks. |
| Defensiveness | Maintain a safer distance and prioritize positioning. |
| Interception | Position the tank to intercept predictable player movement. |
| Evasion | Avoid incoming projectiles and dangerous positions. |
| Unpredictability | Introduce variation into movement to make the AI harder to anticipate. |

**Shooting strategies:**

| Strategy | Objective |
|---|---|
| Direct | Fire toward the player's predicted future position. |
| Ricochet | Calculate projectile trajectories that bounce off walls before reaching the player. |
| Zoning | Fire into the player's likely movement path to restrict or intercept their movement. |

The initial strategy weights are influenced by the player's behavioural profile. For example, a highly predictable player increases the priority of interception and direct attacks, while a defensive player increases the priority of aggression and zoning.

The system also incorporates learned strategy effectiveness.

After each completed round, the AI evaluates the outcomes of its movement and shooting strategies. Shooting effectiveness is measured using the proportion of successful hits for each strategy. Movement effectiveness is evaluated using recorded movement samples and strategy-specific reward calculations.

These outcomes update the corresponding effectiveness estimates using an incremental learning rate. Strategies that have demonstrated greater effectiveness receive increased influence in subsequent decisions, while less effective strategies receive reduced influence.

A confidence-based adjustment prevents the system from overreacting to a small number of observations.

### 5. Tactical Movement and Shooting Controllers

The movement and shooting controllers translate strategic decisions into actions while considering the current game environment.

**Movement Controller**

The movement controller evaluates multiple candidate movement directions and simulates their potential outcomes over a short prediction horizon.

Candidate directions are evaluated based on several factors:

- Progress toward the navigation destination.
- Positioning relative to the player.
- Predicted exposure to incoming missiles.
- Movement unpredictability.
- Collision avoidance and stage boundaries.

Incoming missile trajectories are simulated to identify potentially dangerous positions. The controller then selects the valid movement direction with the highest evaluation score.

The AI also uses A* pathfinding to navigate around obstacles and identify reachable destinations. This provides a navigational foundation for the more dynamic movement decisions.

**Shooting Controller**

The shooting controller evaluates the available shooting strategies using the current positions of both tanks, predicted player movement, and stage geometry.

- Direct shooting aims at the predicted player position.
- Ricochet shooting simulates projectile trajectories at different firing angles to identify paths that reach the player after bouncing off at least one wall.
- Zoning shooting evaluates firing angles that intersect the player's predicted movement corridor.

Each strategy receives a tactical score based on the viability of its potential shot. These scores are combined with the adaptive strategy weights to determine which shooting strategy to select.

This allows the AI to consider both its learned preferences and the immediate tactical situation rather than relying exclusively on either one.

## Experimental Evaluation

The project includes a gameplay statistics system to collect information throughout each round.

Recorded measurements include:

- Player and enemy shooting accuracy.
- Player and enemy movement distance.
- Number of attempts and successful hits for each enemy shooting strategy.
- Round duration.
- Round outcome and score difference.
- Sampled player and enemy movement information.

Round statistics can be exported to a CSV file for further analysis.

The game also provides two AI difficulty options:

- **Easy – Non-Adaptive Learning:** Disables the additional adaptive behaviour analysis and strategy effectiveness updates.
- **Hard – Adaptive Learning:** Enables player behaviour analysis and adaptive strategy effectiveness updates.

The Markov movement model continues to train in both modes. This provides a way to distinguish the effects of movement prediction from the additional adaptive decision-making system.

These modes can be used to compare the AI's behaviour and performance under different learning configurations.

## Gameplay

The objective is to destroy the opposing tank by firing missiles while avoiding incoming attacks.

- Each destroyed tank awards one point to the surviving tank.
- The first tank to reach the configured winning score wins the match.
- Missiles bounce off walls, allowing indirect attacks.
- Holes prevent tanks from travelling through them but do not block projectiles.
- Multiple stages provide different obstacle layouts and tactical opportunities.

### Controls

| Input | Action |
|---|---|
| W / A / S / D | Move the player tank |
| Arrow Keys | Move the player tank |
| Mouse Movement | Aim the tank turret |
| Left Mouse Button | Fire a missile |
| Spacebar | Fire a missile |
| Escape | Quit the game |

## Running the Project

The project is developed using Godot Engine 4.7.

To run the project from source:

1. Clone or download this repository.
2. Open Godot Engine 4.7.
3. Import the project by selecting its `project.godot` file.
4. Run the project using the main scene.

Alternatively, download a standalone build from the repository's **Releases** section.

## Technologies

- Godot Engine 4.7
- GDScript
- Markov Models
- Predictive Modelling
- A* Pathfinding
- Entropy-Based Behaviour Analysis
- Adaptive Decision-Making
- Reward-Based Strategy Evaluation

## Project Information

**Course:** COMP 3106A – Introduction to Artificial Intelligence

**Semester:** Fall 2026

**Project Type:** Individual AI Game Project
