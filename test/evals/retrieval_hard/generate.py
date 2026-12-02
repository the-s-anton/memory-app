"""Generates a harder retrieval eval: ~1,200 pages of a fictional company's memory with
confusable names, updated facts, codenames, identifiers, near-identical dated meeting notes,
long pages with buried facts and facts that need two pages. Seeded, so output is stable.

    python3 test/evals/retrieval_hard/generate.py test/evals/retrieval_hard
writes pages.yml and questions.yml there. Question kinds and scoring: README.md.
"""
import calendar
import random
import re
import sys
import yaml

R = random.Random(20261201)

FIRST = """Aaron Abigail Adel Aiko Alejandro Amara Ananya Andrei Anika Arjun Astrid Beatriz Benedikt
Bianca Bilal Camille Carlos Chen Chiara Chloe Dalia Daniel Dario Deepa Diego Dmitri Elif Elena
Emeka Esme Farah Felix Fiona Freya Gabriel Gita Hana Hamza Hugo Ines Ingrid Isaac Ivan Jae Jamal
Javier Jonas Julia Kaito Kamala Karim Katya Kenji Laila Lars Leila Leon Lina Luca Lucia Mads Malik
Marco Mariam Marta Mateo Maya Mei Mikael Mira Nadia Naveen Nia Nikolai Noor Olga Omar Oscar Paolo
Petra Priya Rafael Rania Ravi Rhea Rohan Rosa Sakura Samir Sana Sergei Shira Silas Sofia Soren
Tariq Thea Tobias Uma Valentina Vikram Wen Yara Yusuf Zara Zoltan""".split()
LAST = """Abbott Acosta Adeyemi Aguilar Ahmed Alvarez Andersen Bauer Becker Bianchi Brandt Byrne
Castillo Chandra Chowdhury Costa Dalton Delgado Dubois Eriksen Fischer Fontaine Forde Gallagher
Garcia Ghosh Greco Gupta Haas Hale Hansen Haddad Ibrahim Iyer Jansen Jovanovic Kaur Kim Klein
Kowalski Kruger Larsen Laurent Lindqvist Lopez Maddox Mahmoud Marsh Mendes Moreau Murphy Nakamura
Navarro Nguyen Novak Okafor Olsen Ortega Park Patel Pereira Petrov Quinn Rahman Reyes Rossi Russo
Sato Schmidt Sharma Shah Silva Sokolov Suzuki Tanaka Torres Vargas Varga Vogel Wagner Walsh Weber
Yamamoto Yilmaz Zhang Zimmermann""".split()
CO_A = """Amber Arc Aster Basalt Birch Blue Bright Cedar Cinder Clear Cobalt Copper Coral Crest
Delta Ember Fern Flint Granite Harbor Haven Iron Juniper Kestrel Lark Linden Lumen Maple Meridian
North Oak Onyx Orbit Pine Prairie Quarry Raven Ridge Sable Sierra Slate Spruce Summit Tidal
Vale Vector Willow Zephyr""".split()
CO_B = """works labs logistics health systems analytics freight robotics foods energy bio capital
retail media mobility payments security cloud learning insurance""".split()
CITIES = ["Columbus, Ohio", "Austin, Texas", "Denver, Colorado", "Toronto", "Berlin", "Lisbon",
  "Leeds", "Cleveland, Ohio", "Raleigh, North Carolina", "Portland, Oregon", "Dublin", "Lyon",
  "Melbourne", "Pune", "Osaka", "Kraków", "Cincinnati, Ohio", "Madison, Wisconsin"]
INDUSTRY = {"logistics": "freight routing", "freight": "freight forwarding", "health": "clinic scheduling",
  "systems": "industrial controls", "analytics": "retail analytics", "robotics": "warehouse robotics",
  "foods": "grocery delivery", "energy": "solar installation", "bio": "lab automation",
  "capital": "venture lending", "retail": "specialty retail", "media": "podcast networks",
  "mobility": "fleet telematics", "payments": "B2B payments", "security": "identity security",
  "cloud": "managed hosting", "learning": "corporate training", "insurance": "small business insurance",
  "works": "construction software", "labs": "developer tools"}
ROLES = ["VP Engineering", "CTO", "Head of Procurement", "Director of Operations", "CFO",
  "Head of Data", "IT Manager", "Head of Customer Success", "Product Lead", "COO",
  "Security Lead", "Platform Engineering Manager"]
PREFS = ["prefers async written updates over meetings", "wants a phone call before any price change",
  "reads email only in the morning, Pacific time", "dislikes slide decks and wants one-page memos",
  "insists on a shared Slack channel for escalations", "asks for invoices to go to the AP inbox, never to her directly",
  "wants quarterly business reviews in person", "prefers Loom videos to live demos",
  "does not take calls on Fridays", "wants every incident report within 24 hours"]
HOBBIES = ["trail running", "competitive chess", "sourdough baking", "restoring old motorcycles",
  "birdwatching", "rock climbing", "playing the cello", "sailing", "woodworking", "marathon swimming"]
TEAMS = ["Platform", "Payments", "Growth", "Data", "Mobile", "Support Tools", "Security", "Billing"]
MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August", "September",
  "October", "November", "December"]
FILLER = [
  "The discussion ran long because several people joined late and needed the background repeated.",
  "Most of the time went to clarifying ownership, since two teams believed they owned the same piece.",
  "Nobody objected to the overall direction, but the details took several rounds to settle.",
  "There was a short detour about the office move, which is tracked elsewhere.",
  "People raised the usual concerns about staffing and the holiday schedule.",
  "The group reviewed the dashboard numbers, which were broadly in line with last month.",
  "A few action items from the previous session were still open and were carried forward.",
  "Someone noted that the documentation is out of date and should be refreshed when time allows.",
  "The conversation touched on hiring, but no decisions were made on that topic here.",
  "Feedback from customers was mixed, with praise for reliability and complaints about the admin screens.",
]

def slugify(text):
    return re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")

pages, questions, used_slugs = [], [], set()

def add_page(title, kind, content, aliases=None):
    slug = slugify(title)
    assert slug not in used_slugs, slug
    used_slugs.add(slug)
    page = {"title": title, "kind": kind, "content": content.strip() + "\n"}
    if aliases:
        page["aliases"] = aliases
    pages.append(page)
    return slug

def q(question, answers, kind, all_needed=False):
    questions.append({"question": question, "answers": answers, "kind": kind,
                      **({"all": True} if all_needed else {})})

def filler(n):
    return " ".join(R.sample(FILLER, n))

# ---- companies -----------------------------------------------------------
companies = []
names_used = set()
while len(companies) < 140:
    a, b = R.choice(CO_A), R.choice(CO_B)
    name = f"{a}{b.capitalize()}" if R.random() < 0.4 else f"{a} {b.capitalize()}"
    if name in names_used:
        continue
    names_used.add(name)
    companies.append({"name": name, "industry": INDUSTRY[b], "city": R.choice(CITIES),
        "arr": R.randrange(18, 240) * 1000, "renewal": f"{R.choice(MONTHS)} {R.randrange(1, 28)}, 2027",
        "po": f"PO-{R.randrange(10000, 99999)}", "seats": R.randrange(10, 900),
        "stage": R.choice(["customer", "customer", "customer", "prospect", "churned"])})

# ---- people (with deliberate near-duplicate names) -------------------------
people = []
full_names = set()
def new_person(first=None, last=None, company=None):
    while True:
        f = first or R.choice(FIRST)
        l = last or R.choice(LAST)
        if f"{f} {l}" not in full_names:
            break
        first = last = None
    full_names.add(f"{f} {l}")
    p = {"first": f, "last": l, "name": f"{f} {l}", "company": company or R.choice(companies),
         "role": R.choice(ROLES), "pref": R.choice(PREFS), "hobby": R.choice(HOBBIES),
         "phone_tz": R.choice(["Eastern", "Central", "Pacific", "CET", "IST", "JST"])}
    people.append(p)
    return p

for _ in range(330):
    new_person()
# confusable pairs: same first name + similar surname, or same full name at different companies
confusables = []
for _ in range(18):
    base = R.choice(people)
    sim = {"Shah": "Sharma", "Kim": "Kimura", "Park": "Parker", "Rossi": "Russo", "Patel": "Pathak",
           "Klein": "Kline", "Hansen": "Hanson", "Novak": "Nowak", "Larsen": "Larson"}
    other_last = sim.get(base["last"], base["last"] + "s")
    twin = new_person(base["first"], other_last)
    confusables.append((base, twin))

# company pages hold champion + procurement contacts
by_company = {}
for p in people:
    by_company.setdefault(p["company"]["name"], []).append(p)

for c in companies:
    staff = by_company.get(c["name"], [])
    champion = staff[0] if staff else None
    c["champion"] = champion
    lines = [f"{c['name']} is a {c['industry']} company based in {c['city']}."]
    if c["stage"] == "customer":
        lines.append(f"They are a customer on an annual contract worth ${c['arr']:,} that renews on {c['renewal']}, covering {c['seats']} seats. Purchase order {c['po']} covers the current term.")
    elif c["stage"] == "prospect":
        lines.append(f"They are a prospect evaluating us for roughly {c['seats']} seats; the quote reference is {c['po']}.")
    else:
        lines.append(f"They were a customer until mid-2026 and churned; the last purchase order was {c['po']}.")
    if champion:
        lines.append(f"Our main contact there is {champion['name']} ({champion['role']}).")
    lines.append(filler(2))
    c["slug"] = add_page(c["name"], "company", "\n\n".join(lines))

for p in people:
    c = p["company"]
    body = (f"{p['name']} is {p['role']} at {c['name']}. {p['first']} {p['pref']}. "
            f"Time zone: {p['phone_tz']}. Outside work, {p['first']} is into {p['hobby']}.\n\n{filler(1)}")
    p["slug"] = add_page(p["name"], "person", body)

# ---- questions: confusable names -------------------------------------------
for base, twin in confusables:
    q(f"What does {twin['name']} from {twin['company']['name']} prefer when we communicate?", [twin["slug"]], "confusable")
    q(f"Which company does {base['first']} {base['last']} work at, and in what role?", [base["slug"]], "confusable")

# ---- lookups by attribute (paraphrase of a person fact) --------------------
for p in R.sample(people, 25):
    q(f"Which contact at {p['company']['name']} is into {p['hobby']}?", [p["slug"]], "attribute")

# ---- identifiers ------------------------------------------------------------
for c in R.sample([c for c in companies if c["stage"] != "prospect"], 15):
    q(f"Which account is {c['po']} for?", [c["slug"]], "identifier")

# ---- typos -----------------------------------------------------------------
def typo(word):
    if len(word) < 5:
        return word
    i = R.randrange(1, len(word) - 2)
    return word[:i] + word[i + 1] + word[i] + word[i + 2:]
for p in R.sample(people, 12):
    q(f"what's {typo(p['first'])} {typo(p['last'])}'s time zone", [p["slug"]], "typo")

# ---- multi-hop: renewal date lives on the company page, hobby on the person page
for c in R.sample([c for c in companies if c["stage"] == "customer" and c["champion"]], 15):
    q(f"Our main contact at the {c['industry']} customer in {c['city']} whose contract renews {c['renewal']}: what are they into outside work?",
      [c["slug"], c["champion"]["slug"]], "multihop", all_needed=True)

# ---- updated facts: role history ------------------------------------------------
movers = R.sample(people, 20)
for p in movers:
    old_co = p["company"]
    new_co = R.choice([c for c in companies if c is not old_co])
    idx = next(i for i, page in enumerate(pages) if page["title"] == p["name"])
    pages[idx]["content"] = (
        f"{p['name']} is now {p['role']} at {new_co['name']}, having joined in {R.choice(MONTHS[8:])} 2026. "
        f"Before that, {p['first']} spent four years at {old_co['name']}. {p['first']} {p['pref']}. "
        f"Time zone: {p['phone_tz']}. Outside work, {p['first']} is into {p['hobby']}.\n\n{filler(1)}\n")
    q(f"Who from {old_co['name']} moved to {new_co['name']} this fall?", [p["slug"]], "moved")

# ---- projects with codenames in the body only ----------------------------------
CODENAMES = ["Heron", "Juniper", "Basilisk", "Tamarind", "Kestrel", "Orca", "Quokka", "Sundial",
  "Lantern", "Mosaic", "Driftwood", "Paperclip", "Saffron", "Tundra", "Velvet", "Wicket"]
GOALS = ["move invoicing from the legacy monolith to the new billing service",
  "replace the homegrown feature-flag system with a managed one",
  "cut cold-start time of the mobile app below two seconds",
  "consolidate three customer databases into one",
  "add SAML single sign-on for enterprise customers",
  "rebuild the search indexer on the event stream",
  "retire the on-premise backup servers",
  "launch usage-based pricing for the API tier",
  "migrate analytics dashboards from Looker to Metabase",
  "introduce regional data residency in the EU",
  "automate the quarterly SOC 2 evidence collection",
  "rewrite the PDF export pipeline",
  "build a self-serve trial for small teams",
  "move CI from Jenkins to GitHub Actions runners",
  "add audit logs to every admin action",
  "unify the notification service across web and mobile"]
projects = []
for code, goal in zip(CODENAMES, GOALS):
    lead = R.choice(people)
    title = goal.split(" ", 1)[1].capitalize() if goal.startswith(("move", "add", "cut")) else goal.capitalize()
    title = re.sub(r"\s+", " ", title)[:60].rstrip()
    status = R.choice(["on track", "slipping by two weeks", "blocked on vendor security review", "in beta with five customers", "paused until Q2"])
    body = (f"The goal of this project is to {goal}. Internally everyone calls it {code}. "
            f"It is led by {lead['name']} on the {R.choice(TEAMS)} team, and the current status is {status}. "
            f"The budget is ${R.randrange(40, 400)}k and the target date is {R.choice(MONTHS)} 2027.\n\n{filler(2)}")
    slug = add_page(title, "project", body)
    projects.append({"code": code, "slug": slug, "status": status, "lead": lead, "goal": goal})
    q(f"What is the status of {code}?", [slug], "codename")
    q(f"Who runs {code}?", [slug], "codename")

# ---- dated meeting notes, nearly identical ------------------------------------
TOPICS = ["on-call rotation", "flaky integration tests", "database upgrade", "error budget",
  "release train cadence", "pager fatigue", "staging costs", "dependency upgrades"]
DECISIONS = ["move to a weekly rotation with a secondary", "quarantine the worst ten tests and fix them in order",
  "delay the upgrade until after the holiday freeze", "freeze feature launches until the budget recovers",
  "ship every Tuesday and Thursday instead of daily", "page only for customer-facing alerts after 10pm",
  "shut staging down on weekends", "batch upgrades on the first Monday of each month",
  "hire a contractor for six weeks", "keep the current process and revisit next month"]
dates = [f"2026-{m:02d}-{d:02d}" for m in range(6, 12) for d in (3, 10, 17, 24)]
for team in TEAMS[:6]:
    for date in R.sample(dates, 14):
        topic = R.choice(TOPICS)
        decision = R.choice(DECISIONS)
        owner = R.choice(people)
        month = MONTHS[int(date[5:7]) - 1]
        day = int(date[8:])
        title = f"{team} sync {date}"
        body = (f"Weekly {team} team sync on {month} {day}, 2026.\n\n## Discussion\n\n{filler(3)}\n\n"
                f"On the {topic}, the team decided to {decision}. {owner['name']} owns the follow-up.\n\n"
                f"## Other notes\n\n{filler(2)}")
        slug = add_page(title, "note", body)
        if R.random() < 0.25:
            q(f"What did the {team} team decide about the {topic} on {month} {day}?", [slug], "dated")

# ---- long pages with buried facts ---------------------------------------------
LONG_TOPICS = ["Engineering handbook", "Security policy", "Sales playbook", "Incident review: November outage",
  "Board update Q3 2026", "Customer support runbook", "Data retention policy", "Onboarding guide for new engineers",
  "Pricing strategy 2027", "Vendor management policy"]
BURIED = [
  ("Production database credentials rotate every {n} days, enforced by the vault policy.", "How often do production database credentials rotate?"),
  ("Laptops must be returned within {n} days of an employee's last day.", "How long does a departing employee have to return their laptop?"),
  ("Discounts above {n} percent need written approval from the CFO.", "What size of discount needs the CFO to approve it?"),
  ("The outage began when a config push set the connection pool to {n} connections.", "What config change set off the outage?"),
  ("Net revenue retention for the quarter came in at {n} percent.", "What was net revenue retention last quarter?"),
  ("Tier-one tickets must get a human reply within {n} minutes during business hours.", "How quickly must a tier-one ticket get a human reply?"),
  ("Raw event logs are deleted after {n} days; aggregates are kept for seven years.", "When are raw event logs deleted?"),
  ("New engineers ship a small change to production within their first {n} days.", "How soon do new engineers ship something to production?"),
  ("The API tier will charge {n} cents per thousand requests above the free allowance.", "What will we charge per thousand API requests above the free allowance?"),
  ("Any vendor that touches customer data needs a security review every {n} months.", "How often must vendors that handle customer data be reviewed?"),
]
for (title, (fact, question)) in zip(LONG_TOPICS, BURIED):
    paragraphs = []
    for s in range(14):
        heading = f"## Section {s + 1}"
        text = " ".join(R.sample(FILLER, 4)) + " " + " ".join(R.sample(FILLER, 3))
        paragraphs.append(f"{heading}\n\n{text}")
    paragraphs.insert(R.randrange(6, 10), f"## Details\n\n{filler(2)} {fact.format(n=R.randrange(7, 95))} {filler(2)}")
    slug = add_page(title, "note", "\n\n".join(paragraphs))
    q(question, [slug], "buried")

# ---- aggregation: customers in a city ------------------------------------------
for city in ["Columbus, Ohio", "Berlin", "Pune"]:
    hits = [c["slug"] for c in companies if c["city"] == city and c["stage"] == "customer"]
    if len(hits) >= 2:
        q(f"Which of our customers are based in {city.split(',')[0]}?", hits, "aggregate", all_needed=True)

# ---- timeline: which project did something in a given month -----------------------
# Appended with its own random generator so the pages and questions above stay identical.
T = random.Random(20261202)
EVENTS = [
  ("Passed the security review", "passed its security review"),
  ("Signed the vendor contract", "signed its vendor contract"),
  ("Shipped the public beta", "shipped its public beta"),
  ("Hired a dedicated designer", "hired a dedicated designer"),
  ("Moved to the new data warehouse", "moved to the new data warehouse"),
  ("Cut cloud spend by a fifth", "cut its cloud spend by a fifth"),
  ("Paused for the reorg", "was paused for the reorg"),
  ("Ran the first customer pilot", "ran its first customer pilot"),
  ("Got budget approval from finance", "got budget approval from finance"),
  ("Lost the tech lead to another team", "lost its tech lead to another team"),
]
ANIMALS = ["Tamarin", "Ocelot", "Narwhal", "Pangolin", "Axolotl", "Capybara", "Wombat", "Lemur",
  "Marmot", "Jackal", "Ibis", "Gecko", "Okapi", "Puffin", "Serval", "Tapir", "Vicuna", "Wallaby",
  "Yak", "Bison", "Caracal", "Dingo", "Egret", "Fennec", "Gibbon", "Hyrax", "Impala", "Kinkajou",
  "Loris", "Mongoose"]
MONTHS = [(y, m) for y in (2025, 2026) for m in range(1, 13) if (y, m) <= (2026, 11)]
by_event_month = {}
for animal in ANIMALS:
    title = f"{animal} project"
    lines = []
    for (event, phrase), (y, m) in zip(T.sample(EVENTS, 8), T.sample(MONTHS, 8)):
        day = T.randrange(1, 29)
        lines.append((f"{y}-{m:02d}-{day:02d}", event))
        by_event_month.setdefault((phrase, y, m), []).append(slugify(title))
    lines.sort(reverse=True)
    timeline = "\n".join(f"- **{d}** | {e} [Source: Ada via Claude, {d}]" for d, e in lines)
    content = (f"The {animal} project is one of this year's internal initiatives. {filler(2)}\n\n"
        f"## Timeline\n{timeline}")
    add_page(title, "project", content)
unique = [(k, v[0]) for k, v in sorted(by_event_month.items()) if len(v) == 1]
for (phrase, y, m), slug in T.sample(unique, 20):
    q(f"Which project {phrase} in {calendar.month_name[m]} {y}?", [slug], "timeline")

out = sys.argv[1]
with open(f"{out}/pages.yml", "w") as f:
    f.write("# Generated by generate.py; do not edit by hand.\n")
    yaml.safe_dump(pages, f, sort_keys=False, allow_unicode=True, width=10000)
with open(f"{out}/questions.yml", "w") as f:
    f.write("# Generated by generate.py; do not edit by hand. all: true means every answer page must be found.\n")
    yaml.safe_dump(questions, f, sort_keys=False, allow_unicode=True, width=10000)
kinds = {}
for x in questions:
    kinds[x["kind"]] = kinds.get(x["kind"], 0) + 1
print(len(pages), "pages", len(questions), "questions", kinds, file=sys.stderr)
