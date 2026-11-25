import 'dish_data.dart';

// Sample recipe steps (later, these come from the database).
// The key is the dish name from dish_data.dart.
const Map<String, List<String>> _sampleSteps = {
  'Pork Sinigang': [
    'Boil water in a pot and add the pork. Skim off the foam that floats on top.',
    'Add the onion and tomato. Simmer for 40 to 50 minutes until the pork is tender.',
    'Add the tamarind and stir until the broth turns sour.',
    'Add the radish and simmer for 5 more minutes.',
    'Add salt to taste. Taste the broth and adjust.',
    'Serve hot with rice.',
  ],
  'Pork Adobo': [
    'Mix the pork, soy sauce, vinegar, and garlic in a pot. Let it rest for 30 minutes.',
    'Bring to a boil. Do not stir for the first 5 minutes so the vinegar loses its sharp smell.',
    'Add the pepper and a cup of water. Cover and simmer for 40 minutes until the pork is tender.',
    'Uncover and simmer until the sauce becomes thick.',
    'Optional: fry the pork pieces in a pan for crispy edges.',
    'Serve hot with rice.',
  ],
  'Pork Menudo': [
    'Heat a little oil in a pot. Saute the garlic and onion until fragrant.',
    'Add the pork and cook until lightly brown.',
    'Add the tomato and cook until soft.',
    'Pour in water and simmer for 30 minutes until the pork is tender.',
    'Add the potato and carrot. Simmer for 15 minutes more.',
    'Add salt to taste and serve hot.',
  ],
  'Tinolang Manok': [
    'Heat a little oil in a pot. Saute the ginger, garlic, and onion until fragrant.',
    'Add the chicken and cook until lightly brown.',
    'Pour in water and simmer for 25 to 30 minutes.',
    'Add the papaya and simmer for 5 to 10 minutes until tender.',
    'Add salt to taste and serve hot.',
  ],
  'Chicken Adobo': [
    'Mix the chicken, soy sauce, vinegar, and garlic in a pot. Let it rest for 30 minutes.',
    'Bring to a boil. Do not stir for the first 5 minutes.',
    'Add the pepper and a half cup of water. Cover and simmer for 30 minutes.',
    'Uncover and simmer until the sauce becomes thick.',
    'Serve hot with rice.',
  ],
  'Ginisang Munggo': [
    'Boil the mung beans in water for 40 to 50 minutes until soft.',
    'In another pan, saute the garlic, onion, and tomato in a little oil.',
    'Add the pork and cook until lightly brown.',
    'Pour in the boiled mung beans with some of its water. Simmer for 10 to 15 minutes.',
    'Add salt to taste and serve hot.',
  ],
};

// Steps for a dish. If the dish has no sample steps, show simple basic steps.
List<String> stepsFor(Dish dish) {
  return _sampleSteps[dish.name] ??
      const [
        'Wash and prepare all the ingredients.',
        'Cook the ingredients in a pot with a little oil.',
        'Add water and simmer until everything is tender.',
        'Add salt to taste.',
        'Serve hot.',
      ];
}
