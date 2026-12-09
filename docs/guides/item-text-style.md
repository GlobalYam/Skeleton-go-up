# Item and condition text style

How to write an item's **Effects** text and a condition's **Description**. Agreed with the
user on 2026-12-10. How the game shows the text is in [Conditions](../conditions.md#how-item-text-describes-them).

## Format

- Every special effect starts with its trigger tag in red, then a colon:
  `[color=red]On-hit[/color]: ...`
- Trigger tags: `On-hit`, `On-crit`, `On-attack`, `On-dash`, `On-hurt`, `On-kill`,
  `On-gold-gained`, `When-worn`.
- **One line per trigger.** Two effects on the same trigger go on the same line, one sentence
  after the other. Two different triggers: two lines, each with its tag.
- Plain stat bonuses are not effects: the UI lists them from the item's stats, so don't repeat
  them in the text. The one exception is the Fedora ("Too good to be true? Crit +100%"), a joke
  item on purpose.
- **Effects text is rules only.** Jokes, quotes and flavour go in the item's **Description**,
  which the UI shows under the effects.
- Looks are not mentioned (trails, colours, duck floaties): only what the item does.

## Sentences

- Short, plain, second person, present tense: "Your attacks last 1 second longer."
- Start with the verb or with "Your ...": "Gain", "Deal", "Heal", "Count down", "Extend",
  "Target gains".
- Full sentences that start with a capital and end in a full stop.
- Say who gets it: "Gain ..." is you, "Target gains ..." is the one hit.
- Chances come first: "25% chance: target gains ..." or "10% chance to heal 5 health."
- Checks are "If ... Otherwise ...": "If you have "Bleed", ... Otherwise ..."

## Numbers and units

- Always exact numbers, never "more", "faster", "nearby" or "half": "+1 damage for every 12 m/s",
  "50% of your weapon damage", "within 3 m".
- Percent with no space: 25%, 5%. Seconds written out: "for 5 seconds", "1 second".
- Multipliers in digits: "3 times longer", "1.5 times as far".
- Distances in m (a reach from you, half an attack's width), speeds in m/s.
- Stat names hyphenated and lowercase: move-speed, attack-speed, attack-velocity, crit-chance,
  stance-damage.

## Conditions

- Named in quotes with a capital: "Bleed", "Heat", "Crit-cultivation". The quotes make the UI
  add the condition's definition under the text, so always use them, and write the name exactly
  as the condition's `condition_name`.
- Always give the duration: Gain "Rush" for 5 seconds. A condition an item keeps going (the
  Stinky Shirt's) says so instead: Gain "Stinky" for as long as you wear it.
- A condition's **Description** (in its file in `Resources/Conditions/`, never in the item) is
  just what it does, signed numbers first: "+5% crit-chance.", "-2 move-speed.", "1 damage every
  second." The game adds the name in front and "(Stacks)" or "(Does not stack)" after, from the
  condition's stacking.

## Examples

```text
[color=red]On-hit[/color]: 25% chance: target gains "Bleed" for 5 seconds.
[color=red]On-dash[/color]: Gain "Heat" for 2 seconds.
[color=red]On-hurt[/color]: 10% chance to heal 5 health.
[color=red]When-worn[/color]: Your dash goes 1.5 times as far.
[color=red]On-hit[/color]: If you have "Bleed", target gains "Bleed" for 5 seconds. Otherwise gain "Bleed" for 5 seconds. Count down every "Curse" on the target by 1 second.
```
