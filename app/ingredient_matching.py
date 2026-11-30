"""Flexible matching with strict ingredient identification."""

import re


_ALIASES = {
    "bangus": "milkfish",
    "talong": "eggplant",
    "sitaw": "string beans",
    "kalabasa": "squash",
    "manok": "chicken",
    "baboy": "pork",
    "baka": "beef",
    "hipon": "shrimp",
    "itlog": "egg",
    "tokwa": "tofu",
    "monggo": "mung beans",
    "munggo": "mung beans",
    "mung bean": "mung beans",
    "puso ng saging": "banana blossom",
    "chayote": "sayote",
    "chayotes": "sayote",
    "eggs": "egg",
    "eggplants": "eggplant",
    "tilapias": "tilapia",
    "shrimps": "shrimp",
    "prawn": "shrimp",
    "prawns": "shrimp",
    "string bean": "string beans",
}


_PATTERN = re.compile(
    r"\b(?:"
    + "|".join(
        re.escape(key)
        for key in sorted(
            _ALIASES,
            key=len,
            reverse=True,
        )
    )
    + r")\b"
)


_DETECTED = frozenset({
    "chicken",
    "pork",
    "beef",
    "milkfish",
    "tilapia",
    "shrimp",
    "egg",
    "eggplant",
    "sayote",
    "mung beans",
})


_DERIVED = re.compile(
    r"^\s+"
    r"(?:(?:flavou?r(?:ed)?|instant)\s+)?"
    r"(?:stock|broth|bouillon|cubes?|paste|"
    r"sauce|powder|seasoning|extract|"
    r"flavou?r(?:ing)?|oil|fat|drippings|"
    r"gravy|noodles|liver)\b"
)


def canonical(value):
    """Normalize complete ingredient names and aliases."""

    words = " ".join(
        re.findall(
            r"[a-z]+",
            str(value or "").lower(),
        )
    )

    return _PATTERN.sub(
        lambda match: _ALIASES[match.group()],
        words,
    )


def _matches(text, term):
    """Match a complete ingredient phrase."""

    pattern = r"\b" + re.escape(term) + r"\b"

    for match in re.finditer(pattern, text):
        if (
            term in _DETECTED
            and _DERIVED.match(text[match.end():])
        ):
            continue

        return True

    return False


def _line_options(raw, terms, main):
    """Interpret one ingredient line and its alternatives."""

    if re.search(
        r"\boptional\b",
        raw,
        re.IGNORECASE,
    ):
        return [frozenset()]

    def handle_parenthesis(match):
        part = match.group(1).strip()

        if re.match(
            r"^or\b",
            part,
            re.IGNORECASE,
        ):
            return " " + part + " "

        if canonical(part) in terms:
            return " " + part + " "

        return " "

    cleaned = canonical(
        re.sub(
            r"\(([^()]*)\)",
            handle_parenthesis,
            raw,
        )
    )

    branches = re.split(
        r"\bor\b",
        cleaned,
    )

    options = [
        frozenset(
            term
            for term in terms
            if _matches(branch, term)
        )
        for branch in branches
    ]

    # Respect the designated version of a dish.
    # Example: Pork Tapa cannot become Beef Tapa.
    if (
        len(options) > 1
        and main
        and any(main in option for option in options)
    ):
        options = [
            option
            for option in options
            if main in option
        ]

    return options


def matched_ingredients(dish, selected):
    """
    Find the largest set of selected ingredients
    that can coexist in one version of a recipe.
    """

    wanted = frozenset(
        filter(
            None,
            map(canonical, selected),
        )
    )

    main = canonical(dish.main_ingredient)

    terms = wanted | (
        {main} if main else set()
    )

    raw = dish.ingredients_raw or []

    if not wanted or not isinstance(raw, list):
        return frozenset()

    states = {frozenset()}

    for line in raw:
        if not isinstance(line, str):
            continue

        options = _line_options(
            line,
            terms,
            main,
        )

        states = {
            covered | (option & wanted)
            for covered in states
            for option in options
        }

        if wanted in states:
            return wanted

        # Discard states that are subsets of
        # another possible ingredient combination.
        maximal = []

        for state in sorted(
            states,
            key=len,
            reverse=True,
        ):
            if not any(
                state <= other
                for other in maximal
            ):
                maximal.append(state)

        states = set(maximal)

    # Deterministic choice when several alternatives
    # provide equal ingredient coverage.
    return min(
        states,
        key=lambda state: (
            -len(state),
            tuple(sorted(state)),
        ),
    )
