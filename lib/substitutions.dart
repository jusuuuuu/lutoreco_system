class IngredientSubstitution {
  final String substitute;
  final String reason;

  const IngredientSubstitution({
    required this.substitute,
    required this.reason,
  });
}

const Map<String, IngredientSubstitution> ingredientSubstitutions = {
  'ampalaya': IngredientSubstitution(
    substitute: 'Pechay or mustasa (mustard greens)',
    reason: 'Provides a mild leafy bitterness and crisp texture in stir-fries like pinakbet without overpowering the dish.',
  ),
  'annatto oil': IngredientSubstitution(
    substitute: 'Cooking oil + paprika or turmeric',
    reason: 'Imparts the warm reddish-orange color and subtle earthy aroma to palabok and inasal.',
  ),
  'baby corn': IngredientSubstitution(
    substitute: 'Carrots (sliced into coins) or celery',
    reason: 'Delivers a similar sweet crunch and firm bite in stir-fries like chop suey.',
  ),
  'banana blossom': IngredientSubstitution(
    substitute: 'Shredded cabbage or unripe jackfruit',
    reason: 'Mimics the tender, layered texture and absorbs rich coconut or vinegar-soy sauces well.',
  ),
  'bay leaf': IngredientSubstitution(
    substitute: 'Dried oregano or thyme (small pinch)',
    reason:
        'Adds subtle herbal, woody warmth to braised adobo and tomato stews.',
  ),
  'beef': IngredientSubstitution(
    substitute: 'Pork shoulder (kasim) or chicken thigh',
    reason: 'Offers rich, hearty protein that becomes tender when slow-simmered in kaldereta, mechado, or nilaga.',
  ),
  'bell pepper': IngredientSubstitution(
    substitute: 'Carrots (thinly sliced) or celery',
    reason: 'Adds mild sweetness, color contrast, and a crisp-tender bite to tomato-based stews like afritada and menudo.',
  ),
  'bihon noodles': IngredientSubstitution(
    substitute: 'Sotanghon (glass noodles) or thin angel hair pasta',
    reason: 'Absorbs savory broth cleanly and holds a light, springy strand texture in stir-fried pancit.',
  ),
  'butter': IngredientSubstitution(
    substitute: 'Margarine or cooking oil',
    reason: 'Adds richness, browning, and smooth mouthfeel to garlic rice and bistek.',
  ),
  'cabbage': IngredientSubstitution(
    substitute: 'Pechay or napa cabbage (wombok)',
    reason: 'Offers the same mild, slightly sweet flavor and tender crunch in soups and pancit.',
  ),
  'calamansi': IngredientSubstitution(
    substitute: 'Lemon, lime, or cane vinegar',
    reason: 'Supplies bright citrus acidity to balance salty, rich, or fried dishes.',
  ),
  'carrot': IngredientSubstitution(
    substitute: 'Sayote or sweet potato (kamote)',
    reason: 'Matches the subtle sweetness, firm body, and color needed in stews, soups, and pancit.',
  ),
  'cauliflower': IngredientSubstitution(
    substitute: 'Broccoli or thick cabbage wedges',
    reason: 'Holds up well to high-heat stir-frying while soaking up savory sauces like chop suey.',
  ),
  'chicken': IngredientSubstitution(
    substitute: 'Pork or firm tofu',
    reason: 'Adapts easily to soy-vinegar, ginger, or tomato-based sauces while providing similar savory bulk.',
  ),
  'chili': IngredientSubstitution(
    substitute: 'Black pepper or chili flakes / cayenne',
    reason: 'Recreates the warming heat and sharp kick when fresh siling labuyo or siling haba is unavailable.',
  ),
  'coconut milk': IngredientSubstitution(
    substitute: 'Evaporated milk or diluted coconut cream (1:1 with water)',
    reason: 'Provides rich, velvety body to ginataan and Bicol express.',
  ),
  'cooking oil': IngredientSubstitution(
    substitute: 'Butter, margarine, or lard',
    reason: 'Provides the fat medium needed to sauté aromatics and prevent sticking.',
  ),
  'corn': IngredientSubstitution(
    substitute: 'Green peas or diced carrots',
    reason: 'Adds bursts of natural sweetness and tender texture to soups, rice dishes, and ginataan.',
  ),
  'cornstarch': IngredientSubstitution(
    substitute: 'All-purpose flour or cassava/potato starch',
    reason: 'Thickens sauces and gravies in lomi, palabok, and chop suey when mixed with cold water.',
  ),
  'crushed chicharon': IngredientSubstitution(
    substitute: 'Fried garlic bits, toasted peanuts, or crispy tofu',
    reason: 'Replaces the salty, airy crunch sprinkled on top of palabok, batchoy, and munggo.',
  ),
  'curry powder': IngredientSubstitution(
    substitute: 'Turmeric + cumin + chili powder',
    reason: 'Recreates the warm, earthy, golden-spiced profile of Filipino chicken curry.',
  ),
  'egg': IngredientSubstitution(
    substitute: 'Firm tofu (for protein) or cornstarch slurry (for binding)',
    reason: 'Adds protein richness in dishes or acts as a binder in patties and batters.',
  ),
  'eggplant': IngredientSubstitution(
    substitute: 'Zucchini or okra',
    reason: 'Provides a soft, creamy interior that absorbs savory broths and shrimp paste in pinakbet or sinigang.',
  ),
  'elbow macaroni': IngredientSubstitution(
    substitute: 'Penne, fusilli, or broken spaghetti',
    reason: 'Traps creamy broth and milk evenly in chicken sopas.',
  ),
  'evaporated milk': IngredientSubstitution(
    substitute: 'Fresh whole milk or coconut milk',
    reason: 'Adds creamy richness to sopas, champorado, and creamy sauces.',
  ),
  'fish balls': IngredientSubstitution(
    substitute: 'Squid balls, chicken balls, or sliced hotdog',
    reason: 'Provides bouncy, savory bite-sized protein for noodle soups and stir-fries.',
  ),
  'fish sauce': IngredientSubstitution(
    substitute: 'Soy sauce or salt',
    reason: 'Supplies concentrated salty umami depth to soups, tinola, and gisa bases.',
  ),
  'garlic': IngredientSubstitution(
    substitute: 'Garlic powder (1/4 tsp per clove) or shallots',
    reason: 'Delivers the essential pungent, savory aromatic base of Filipino gisa (sautéing).',
  ),
  'ginger': IngredientSubstitution(
    substitute: 'Lemongrass (tanglad) or ground ginger',
    reason: 'Cuts through fishy or poultry odors with a warm, zesty aroma in tinola and arroz caldo.',
  ),
  'green peas': IngredientSubstitution(
    substitute: 'Chopped string beans (sitaw) or corn',
    reason: 'Adds mild sweetness and bright green color to menudo, afritada, and fried rice.',
  ),
  'hotdog': IngredientSubstitution(
    substitute: 'Chorizo/longganisa or ham',
    reason: 'Adds smoky, slightly sweet meatiness and red color contrast to Filipino spaghetti and menudo.',
  ),
  'kangkong': IngredientSubstitution(
    substitute: 'Spinach, pechay, or malunggay',
    reason: 'Wilts quickly in hot sour or savory broths while adding fresh leafy greens to sinigang.',
  ),
  'lemongrass': IngredientSubstitution(
    substitute: 'Ginger + calamansi or lemon zest',
    reason: 'Replicates the bright, citrusy-herbal aroma used to deodorize and flavor grilled or simmered meats.',
  ),
  'liver spread': IngredientSubstitution(
    substitute: 'Mashed chicken/pork liver or a spoonful of peanut butter',
    reason: 'Thickens stews like kaldereta and menudo while adding rich, savory umami body.',
  ),
  'lomi noodles': IngredientSubstitution(
    substitute: 'Fresh egg noodles (miki) or thick udon noodles',
    reason: 'Provides thick, chewy strands capable of carrying heavy, cornstarch-thickened gravy.',
  ),
  'lumpia wrappers': IngredientSubstitution(
    substitute: 'Rice paper or thin crepes',
    reason:
        'Wraps fillings tightly and crisps up golden brown when deep-fried.',
  ),
  'malunggay': IngredientSubstitution(
    substitute: 'Spinach or kangkong',
    reason: 'Provides tender, nutrient-dense leaves that cook in seconds in tinola or munggo.',
  ),
  'miki noodles': IngredientSubstitution(
    substitute: 'Canton noodles or boiled spaghetti',
    reason: 'Delivers hearty, chewy wheat noodles for pancit and noodle soups.',
  ),
  'milkfish': IngredientSubstitution(
    substitute: 'Tilapia or galunggong (mackerel scad)',
    reason: 'Holds together well when pan-fried, simmered in vinegar (paksiw), or cooked in coconut milk.',
  ),
  'mung beans': IngredientSubstitution(
    substitute: 'Red or green lentils',
    reason: 'Breaks down into a creamy, earthy, protein-rich stew with a very similar cooking time.',
  ),
  'okra': IngredientSubstitution(
    substitute: 'Eggplant or string beans',
    reason:
        'Adds tender body to sour broths and stews with a mild vegetal flavor.',
  ),
  'onion': IngredientSubstitution(
    substitute: 'Shallots (sibuyas Tagalog) or spring onion bulbs',
    reason: 'Forms the sweet, aromatic foundation of nearly every sautéed Filipino dish.',
  ),
  'oyster sauce': IngredientSubstitution(
    substitute: 'Soy sauce + a pinch of sugar and cornstarch',
    reason: 'Delivers a glossy, sweet-savory umami glaze for stir-fries and pancit.',
  ),
  'palabok sauce mix': IngredientSubstitution(
    substitute: 'Cornstarch + annatto oil + shrimp/chicken broth + patis',
    reason: 'Replicates the thick, savory, orange seafood gravy from scratch.',
  ),
  'papaya': IngredientSubstitution(
    substitute: 'Sayote or radish (labanos)',
    reason:
        'Absorbs chicken broth cleanly while staying tender-crisp in tinola.',
  ),
  'pechay': IngredientSubstitution(
    substitute: 'Cabbage, kangkong, or spinach',
    reason: 'Offers crisp stems and tender green leaves that wilt evenly in soups and stir-fries.',
  ),
  'pepper': IngredientSubstitution(
    substitute: 'Chili flakes or paprika',
    reason: 'Adds mild pungent heat and aromatic warmth across savory Filipino dishes.',
  ),
  'pork': IngredientSubstitution(
    substitute: 'Chicken or beef',
    reason: 'Matches the savory fat and meaty texture required in adobo, sinigang, sisig, and menudo.',
  ),
  'potato': IngredientSubstitution(
    substitute: 'Sayote or taro (gabi)',
    reason: 'Adds hearty starch, bulk, and mild thickening to braised stews like adobo, mechado, and kaldereta.',
  ),
  'radish': IngredientSubstitution(
    substitute: 'Sayote or turnip (singkamas)',
    reason: 'Contributes a clean, mildly peppery crunch and absorbs sour broths well in sinigang.',
  ),
  'raisins': IngredientSubstitution(
    substitute: 'Brown sugar or chopped dates / cranberries',
    reason: 'Provides pockets of fruity sweetness that balance savory tomato sauces in menudo.',
  ),
  'rice': IngredientSubstitution(
    substitute: 'Oats (for lugaw/arroz caldo) or cauliflower rice',
    reason: 'Acts as the neutral, starchy base that absorbs savory broths or pairs with ulam.',
  ),
  'salt': IngredientSubstitution(
    substitute: 'Fish sauce (patis) or soy sauce',
    reason: 'Enhances overall flavor and balances sweetness and acidity.',
  ),
  'sayote': IngredientSubstitution(
    substitute: 'Green papaya or potato',
    reason: 'Shares the same neutral, slightly sweet flavor and tender texture in tinola and ginisang gulay.',
  ),
  'shrimp': IngredientSubstitution(
    substitute: 'Squid, chicken strips, or crab sticks',
    reason: 'Cooks quickly and provides sweet seafood/umami flavor in pancit, sinigang, and ginataan.',
  ),
  'shrimp paste': IngredientSubstitution(
    substitute: 'Fish sauce (patis) or anchovy paste',
    reason: 'Provides pungent, fermented seafood umami essential for pinakbet and kare-kare.',
  ),
  'sinigang mix': IngredientSubstitution(
    substitute: 'Fresh tamarind, calamansi, vinegar, or green mango',
    reason: 'Provides the signature sour broth base for sinigang.',
  ),
  'snow peas': IngredientSubstitution(
    substitute: 'String beans (sitaw) or green peas',
    reason: 'Gives a crisp, sweet snap and vibrant green color to chop suey and pancit.',
  ),
  'soy sauce': IngredientSubstitution(
    substitute: 'Fish sauce (patis) or Worcestershire sauce + salt',
    reason: 'Contributes dark color, salinity, and savory depth to adobo, bistek, and pancit.',
  ),
  'spinach': IngredientSubstitution(
    substitute: 'Kangkong or malunggay',
    reason: 'Wilts rapidly into broths and stews without altering the core flavor profile.',
  ),
  'spring onion': IngredientSubstitution(
    substitute: 'Finely minced red/white onion or chives',
    reason: 'Supplies mild onion freshness as a garnish or aromatic in lugaw, lomi, and sisig.',
  ),
  'squash': IngredientSubstitution(
    substitute: 'Sweet potato (kamote) or carrots',
    reason: 'Breaks down into a naturally sweet, creamy base that thickens coconut milk dishes like ginataan.',
  ),
  'squid': IngredientSubstitution(
    substitute: 'Shrimp or firm white fish fillet',
    reason: 'Offers a tender, mild seafood bite that absorbs adobo or coconut sauces well.',
  ),
  'star anise': IngredientSubstitution(
    substitute: 'Chinese five-spice powder or a pinch of cinnamon + clove',
    reason: 'Supplies the warm, sweet licorice aroma used in beef pares and braised pork.',
  ),
  'string beans': IngredientSubstitution(
    substitute: 'Snow peas or okra',
    reason: 'Provides firm, crisp-tender pods that hold up in sinigang, pinakbet, and adobong sitaw.',
  ),
  'sugar': IngredientSubstitution(
    substitute: 'Honey, muscovado, or condensed milk',
    reason: 'Balances salty soy/fish sauce and acidic vinegar/tomatoes.',
  ),
  'tablea': IngredientSubstitution(
    substitute: 'Unsweetened cocoa powder + a little butter or oil',
    reason: 'Delivers the deep, roasted chocolate richness required for champorado.',
  ),
  'tamarind leaves': IngredientSubstitution(
    substitute: 'Sinigang mix, calamansi, or vinegar',
    reason: 'Delivers the natural sour tang needed for sinampalukang manok or sinigang.',
  ),
  'tilapia': IngredientSubstitution(
    substitute: 'Milkfish (bangus) or galunggong',
    reason: 'Works identically for frying and simmering in coconut milk or sweet-sour sauces.',
  ),
  'tinapa': IngredientSubstitution(
    substitute: 'Smoked bacon bits or flaked tuna + soy sauce',
    reason:
        'Replicates the deep smoky, salty umami flavor in palabok and munggo.',
  ),
  'tofu': IngredientSubstitution(
    substitute: 'Cubed chicken breast or eggplant',
    reason: 'Absorbs soy, vinegar, and oyster sauces readily while providing hearty texture in tokwa\'t baboy or adobo.',
  ),
  'tomato': IngredientSubstitution(
    substitute: 'Tomato sauce, diluted tomato paste, or vinegar',
    reason: 'Adds acidity, umami, and moisture to gisa bases, sarciado, and broths.',
  ),
  'tomato sauce': IngredientSubstitution(
    substitute: 'Simmered fresh tomatoes or tomato paste + water',
    reason:
        'Creates the rich, tangy red base for afritada, menudo, and kaldereta.',
  ),
  'unripe jackfruit': IngredientSubstitution(
    substitute: 'Banana blossom or heart of palm (ubod)',
    reason: 'Mimics the fibrous, meaty texture that absorbs rich coconut milk in ginataang langka.',
  ),
  'vinegar': IngredientSubstitution(
    substitute: 'Calamansi juice, lemon juice, or sinigang mix',
    reason: 'Provides the sharp acidity that tenderizes meat and balances adobo or paksiw.',
  ),
  'water': IngredientSubstitution(
    substitute: 'Chicken, pork, or vegetable broth',
    reason: 'Functions as the simmering liquid while boosting overall savory depth.',
  ),
};

const Map<String, String> _ingredientAliases = {
  'green papaya': 'papaya',
  'unripe papaya': 'papaya',
  'patis': 'fish sauce',
  'sitaw': 'string beans',
  'langka': 'unripe jackfruit',
  'bangus': 'milkfish',
  'kalamansi': 'calamansi',
  'sibuyas': 'onion',
  'bawang': 'garlic',
  'luya': 'ginger',
  'talong': 'eggplant',
  'kalabasa': 'squash',
  'labanos': 'radish',
  'chicharon': 'crushed chicharon',
};

IngredientSubstitution? getIngredientSubstitution(String ingredient) {
  var key = ingredient.trim().toLowerCase();

  // Remove parenthetical notes like "milkfish (bangus)"
  key = key.replaceAll(RegExp(r'\s*\(.*?\)'), '').trim();

  if (ingredientSubstitutions.containsKey(key)) {
    return ingredientSubstitutions[key];
  }
  if (_ingredientAliases.containsKey(key)) {
    return ingredientSubstitutions[_ingredientAliases[key]!];
  }

  // Handle plurals like "tomatoes" -> "tomato", "eggs" -> "egg"
  if (key.endsWith('es') &&
      ingredientSubstitutions.containsKey(key.substring(0, key.length - 2))) {
    return ingredientSubstitutions[key.substring(0, key.length - 2)];
  }
  if (key.endsWith('s') &&
      ingredientSubstitutions.containsKey(key.substring(0, key.length - 1))) {
    return ingredientSubstitutions[key.substring(0, key.length - 1)];
  }

  return null;
}
