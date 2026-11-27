# Spec Delta

## ADDED Requirements

### Requirement: Arena previews depict the playable level
The arena selector SHALL show a crisp pixel-art preview that depicts the actual playable geometry of each corresponding catalog arena.

#### Scenario: Preview a selected arena
- **WHEN** an arena is highlighted in the selector
- **THEN** its preview shows the same bounds, floor, platforms, and walls as that arena's playable level rather than a generic illustration

#### Scenario: Preview a cleaned arena
- **WHEN** test props are removed from a playable arena
- **THEN** its preview no longer depicts those props and remains a faithful representation of the updated layout
