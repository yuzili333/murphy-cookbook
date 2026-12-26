#!/usr/bin/env bash
# Refresh the Mastra and offline Web catalogs on a Mac after changing the iPhone recipes.
set -euo pipefail
cd "$(dirname "$0")/.."
src=apps/ios/MurphyCookbook/Phone
dest=apps/frontend/src/kitchen/catalog.json
tmp=$(mktemp)
trap 'unlink "$tmp"' EXIT
{
  echo 'import Foundation'
  sed -n '/^enum Meal:/,/^extension PhoneDish/ { /^extension PhoneDish/!p; }' "$src/PhoneMeals.swift"
  cat <<'SWIFT'
struct PhoneDish: Encodable {
  struct Food: Encodable { let name, quantity: String }
  struct Step: Encodable {
    let title, description: String
    let parentAction: String?
    let image: String?
    let seconds: Int?
  }
  let id, name, tools, fact: String
  let minutes: Int
  let meal: Meal
  let avoid: [String]
  let protein: Bool
  let ingredients: [Food]
  let steps: [Step]
  init(_ photo: String, _ name: String, minutes: Int, meal: Meal, contains: Set<Restriction>,
    tools: String, fact: String, images: [String] = [], timers: [Int: Int] = [:], protein: Bool = false,
    ingredients: [(String, String)], steps: [(String, String, String?)]) {
    id = photo; self.name = name; self.meal = meal; self.minutes = minutes
    self.tools = tools; self.fact = fact; self.protein = protein
    avoid = contains.map(\.rawValue).sorted()
    self.ingredients = ingredients.map(Food.init)
    self.steps = steps.enumerated().map { i,s in
      Step(title: s.0, description: s.1, parentAction: s.2,
        image: images.indices.contains(i) ? images[i] : nil, seconds: timers[i])
    }
  }
SWIFT
  sed -n '/^  static let all =$/,/^}/p' "$src/PhoneCatalog.swift"
  sed -n '/^extension PhoneDish/,$p' "$src/PhoneMeals.swift"
  sed -n '/^struct PantryItem:/,/^  static func photo/ { /^  static func photo/!p; }' "$src/PhoneCatalog.swift"
  cat <<'SWIFT'
}
struct Catalog: Encodable {
  let dishes = PhoneDish.all
  let pantry = PantryItem.all.map { ["id":$0.id, "name":$0.name] }
  let exclusions = Restriction.allCases.map(\.rawValue)
}
let encoder = JSONEncoder()
encoder.outputFormatting = [.sortedKeys, .prettyPrinted, .withoutEscapingSlashes]
precondition(!PhoneDish.all.isEmpty && !PantryItem.all.isEmpty)
print(String(decoding: try encoder.encode(Catalog()), as: UTF8.self))
SWIFT
} | swift - > "$tmp"
node scripts/build-chat-catalog.mjs "$tmp"
if [[ ${1:-} != --server-only ]]; then install -m 0644 "$tmp" "$dest"; fi
