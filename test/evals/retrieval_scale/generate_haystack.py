"""Generates distractor pages ("haystack") for the scale eval: thousands of companies, people,
projects, weekly notes and long documents that look like the hard eval's pages but never answer
its questions. Seeded per account, so output is stable.

    python3 test/evals/retrieval_scale/generate_haystack.py OUT_DIR NAME PAGES SEED
writes OUT_DIR/NAME.yml. The hard eval's pages.yml is read so no title, purchase order,
codename, renewal date or meeting date collides with an answer. See README.md.
"""
import os
import random
import re
import sys
import yaml

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "retrieval_hard"))
out, name, total, seed = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
R = random.Random(seed)

HARD = os.path.join(os.path.dirname(__file__), "..", "retrieval_hard", "pages.yml")
hard_pages = yaml.safe_load(open(HARD))
hard_text = "\n".join(p["title"] + "\n" + p["content"] for p in hard_pages)
taken_titles = {p["title"].lower() for p in hard_pages}
taken_pos = set(re.findall(r"PO-\d{5}", hard_text))

FIRST = """Aaron Abigail Adel Aiko Alejandro Amara Ananya Andrei Anika Arjun Astrid Beatriz Benedikt
Bianca Bilal Camille Carlos Chen Chiara Chloe Dalia Daniel Dario Deepa Diego Dmitri Elif Elena
Emeka Esme Farah Felix Fiona Freya Gabriel Gita Hana Hamza Hugo Ines Ingrid Isaac Ivan Jae Jamal
Javier Jonas Julia Kaito Kamala Karim Katya Kenji Laila Lars Leila Leon Lina Luca Lucia Mads Malik
Marco Mariam Marta Mateo Maya Mei Mikael Mira Nadia Naveen Nia Nikolai Noor Olga Omar Oscar Paolo
Petra Priya Rafael Rania Ravi Rhea Rohan Rosa Sakura Samir Sana Sergei Shira Silas Sofia Soren
Tariq Thea Tobias Uma Valentina Vikram Wen Yara Yusuf Zara Zoltan Ada Bruno Cora Dante Edith
Femi Greta Hiro Ilse Joao Kofi Lena Milo Nils Orla Pia Quentin Ruth Sven Tomas Ugo Vera Wanda
Xavier Yuki Zane""".split()
LAST = """Abbott Acosta Adeyemi Aguilar Ahmed Alvarez Andersen Bauer Becker Bianchi Brandt Byrne
Castillo Chandra Chowdhury Costa Dalton Delgado Dubois Eriksen Fischer Fontaine Forde Gallagher
Garcia Ghosh Greco Gupta Haas Hale Hansen Haddad Ibrahim Iyer Jansen Jovanovic Kaur Kim Klein
Kowalski Kruger Larsen Laurent Lindqvist Lopez Maddox Mahmoud Marsh Mendes Moreau Murphy Nakamura
Navarro Nguyen Novak Okafor Olsen Ortega Park Patel Pereira Petrov Quinn Rahman Reyes Rossi Russo
Sato Schmidt Sharma Shah Silva Sokolov Suzuki Tanaka Torres Vargas Varga Vogel Wagner Walsh Weber
Yamamoto Yilmaz Zhang Zimmermann Achebe Barros Carvalho Dimitrov Ekström Ferreira Gonzaga Horvat
Ito Jensen Kovac Lund Mehta Nilsen Oyelaran Popescu Qureshi Richter Sandoval Toth Ueda Vasquez
Wiśniewski Xu Yadav Zielinski""".split()
CO_A = """Amber Arc Aster Basalt Birch Blue Bright Cedar Cinder Clear Cobalt Copper Coral Crest
Delta Ember Fern Flint Granite Harbor Haven Iron Juniper Kestrel Lark Linden Lumen Maple Meridian
North Oak Onyx Orbit Pine Prairie Quarry Raven Ridge Sable Sierra Slate Spruce Summit Tidal
Vale Vector Willow Zephyr Alder Bay Canyon Dune Echo Falcon Glacier Hollow Indigo Jade Keystone
Lagoon Mesa Nimbus Opal Pebble Quartz Redwood Sage Thistle Umber Verdant Wren Yarrow""".split()
CO_B = """works labs logistics health systems analytics freight robotics foods energy bio capital
retail media mobility payments security cloud learning insurance""".split()
SUFFIX = ["", "", "", " Group", " Partners", " Co", " Holdings", " Collective", " Studio", " Industries"]
# Cities the aggregate questions ask about stay out, so a distractor never becomes an answer.
CITIES = ["Austin, Texas", "Denver, Colorado", "Toronto", "Lisbon", "Leeds", "Cleveland, Ohio",
  "Raleigh, North Carolina", "Portland, Oregon", "Dublin", "Lyon", "Melbourne", "Osaka", "Kraków",
  "Cincinnati, Ohio", "Madison, Wisconsin", "Seattle", "Boston", "Amsterdam", "Madrid", "Warsaw",
  "Singapore", "Nairobi", "São Paulo", "Montreal", "Edinburgh", "Tallinn", "Seoul", "Bangalore"]
INDUSTRY = {"logistics": "freight routing", "freight": "freight forwarding", "health": "clinic scheduling",
  "systems": "industrial controls", "analytics": "retail analytics", "robotics": "warehouse robotics",
  "foods": "grocery delivery", "energy": "solar installation", "bio": "lab automation",
  "capital": "venture lending", "retail": "specialty retail", "media": "podcast networks",
  "mobility": "fleet telematics", "payments": "B2B payments", "security": "identity security",
  "cloud": "managed hosting", "learning": "corporate training", "insurance": "small business insurance",
  "works": "construction software", "labs": "developer tools"}
ROLES = ["VP Engineering", "CTO", "Head of Procurement", "Director of Operations", "CFO",
  "Head of Data", "IT Manager", "Head of Customer Success", "Product Lead", "COO",
  "Security Lead", "Platform Engineering Manager", "Staff Engineer", "General Counsel",
  "Head of Finance", "Account Executive", "Solutions Architect", "Chief of Staff"]
PREFS = ["prefers async written updates over meetings", "wants a phone call before any price change",
  "reads email only in the morning, Pacific time", "dislikes slide decks and wants one-page memos",
  "insists on a shared Slack channel for escalations", "wants quarterly business reviews in person",
  "prefers Loom videos to live demos", "does not take calls on Fridays",
  "wants every incident report within 24 hours", "likes a short agenda the day before any call",
  "asks for pricing in euros", "wants legal copied on every contract email"]
HOBBIES = ["trail running", "competitive chess", "sourdough baking", "restoring old motorcycles",
  "birdwatching", "rock climbing", "playing the cello", "sailing", "woodworking", "marathon swimming",
  "pottery", "amateur astronomy", "salsa dancing", "fly fishing", "beekeeping", "cycling tours"]
TEAMS = ["Platform", "Payments", "Growth", "Data", "Mobile", "Support Tools", "Security", "Billing",
  "Infrastructure", "Design", "Search", "Identity"]
MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August", "September",
  "October", "November", "December"]
CODENAMES = ["Albatross", "Bramble", "Cobalt", "Dingo", "Ember", "Falcon", "Gecko", "Hazel",
  "Ibis", "Jackal", "Koala", "Lynx", "Marlin", "Nectar", "Ocelot", "Pumice", "Quill", "Rook",
  "Sparrow", "Thimble", "Umbra", "Vortex", "Walrus", "Yucca", "Zinnia", "Acorn", "Beacon",
  "Cypress", "Dahlia", "Echo"]
TOPICS = ["on-call rotation", "flaky integration tests", "database upgrade", "error budget",
  "release train cadence", "pager fatigue", "staging costs", "dependency upgrades", "hiring plan",
  "roadmap review", "customer escalations", "cloud spend", "accessibility audit", "API deprecations"]
DECISIONS = ["move to a weekly rotation with a secondary", "quarantine the worst ten tests and fix them in order",
  "delay the upgrade until after the holiday freeze", "freeze feature launches until the budget recovers",
  "ship every Tuesday and Thursday instead of daily", "page only for customer-facing alerts after 10pm",
  "shut staging down on weekends", "batch upgrades on the first Monday of each month",
  "hire a contractor for six weeks", "keep the current process and revisit next month",
  "write a one-page proposal before the next sync", "ask finance for a second quote"]
SUBJECTS = ["The team", "Engineering", "The vendor", "Finance", "Support", "Product", "The working group",
  "Leadership", "The on-call engineer", "Sales", "The design review", "Legal", "Operations", "The customer"]
VERBS = ["reviewed", "questioned", "agreed on", "pushed back on", "documented", "postponed", "estimated",
  "summarised", "re-scoped", "flagged risks in", "asked for data on", "signed off on", "compared options for"]
OBJECTS = ["the migration timeline", "the staffing plan", "the quarterly targets", "the renewal terms",
  "the rollout checklist", "the dashboard metrics", "the incident follow-ups", "the pricing model",
  "the onboarding flow", "the security questionnaire", "the capacity forecast", "the backlog of bugs",
  "the documentation gaps", "the vendor shortlist", "the support macros", "the test coverage report",
  "the launch announcement", "the data retention rules", "the contract redlines", "the budget variance"]
TAILS = ["", " before the end of the month", " with input from two other teams", " after a long debate",
  " without reaching a decision", " and assigned owners", " for the third time this quarter",
  " pending a customer call", " once the numbers came in", " in a short side meeting"]

def sentence():
    return f"{R.choice(SUBJECTS)} {R.choice(VERBS)} {R.choice(OBJECTS)}{R.choice(TAILS)}."

def prose(n):
    return " ".join(sentence() for _ in range(n))

def slugify(text):
    return re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")

pages, titles = [], set(taken_titles)
def add_page(title, kind, content):
    if title.lower() in titles or slugify(title) in {slugify(t) for t in ()}:
        return False
    titles.add(title.lower())
    pages.append({"title": title, "kind": kind, "content": content.strip() + "\n"})
    return True

def po():
    while True:
        value = f"PO-{R.randrange(10000, 99999)}"
        if value not in taken_pos:
            taken_pos.add(value)
            return value

share = {"company": 0.14, "person": 0.40, "project": 0.04, "note": 0.30, "long": 0.12}
companies = []
while len(companies) < int(total * share["company"]):
    a, b = R.choice(CO_A), R.choice(CO_B)
    base = f"{a}{b.capitalize()}" if R.random() < 0.4 else f"{a} {b.capitalize()}"
    company = {"name": base + R.choice(SUFFIX), "industry": INDUSTRY[b], "city": R.choice(CITIES)}
    stage = R.choice(["customer", "customer", "prospect", "churned"])
    renewal = f"{R.choice(MONTHS)} {R.randrange(1, 28)}, {R.choice([2027, 2028])}"
    lines = [f"{company['name']} is a {company['industry']} company based in {company['city']}."]
    if stage == "customer":
        lines.append(f"They are a customer on an annual contract worth ${R.randrange(18, 240) * 1000:,} that renews on {renewal}, covering {R.randrange(10, 900)} seats. Purchase order {po()} covers the current term.")
    elif stage == "prospect":
        lines.append(f"They are a prospect evaluating us for roughly {R.randrange(10, 900)} seats; the quote reference is {po()}.")
    else:
        lines.append(f"They were a customer until 2025 and churned; the last purchase order was {po()}.")
    lines.append(prose(3))
    if add_page(company["name"], "company", "\n\n".join(lines)):
        companies.append(company)

people = []
while len(people) < int(total * share["person"]):
    person = {"name": f"{R.choice(FIRST)} {R.choice(LAST)}", "company": R.choice(companies)}
    first = person["name"].split()[0]
    body = (f"{person['name']} is {R.choice(ROLES)} at {person['company']['name']}. {first} {R.choice(PREFS)}. "
            f"Time zone: {R.choice(['Eastern', 'Central', 'Pacific', 'CET', 'IST', 'JST', 'GMT'])}. "
            f"Outside work, {first} is into {R.choice(HOBBIES)}.\n\n{prose(2)}")
    if add_page(person["name"], "person", body):
        people.append(person)

for i in range(int(total * share["project"])):
    code = f"{R.choice(CODENAMES)}-{i + 1}"
    lead = R.choice(people)
    title = f"{R.choice(['Rebuild', 'Migrate', 'Retire', 'Launch', 'Harden', 'Simplify'])} {R.choice(OBJECTS)[4:]} ({R.choice(TEAMS)} {i + 1})"
    body = (f"Internally this project is called {code}. It is led by {lead['name']} on the "
            f"{R.choice(TEAMS)} team, with a budget of ${R.randrange(40, 400)}k and a target date in "
            f"{R.choice(MONTHS)} {R.choice([2027, 2028])}.\n\n## Background\n\n{prose(6)}\n\n## Plan\n\n{prose(6)}")
    add_page(title, "project", body)

# Weekly notes avoid the hard eval's meeting days (the 3rd, 10th, 17th and 24th of each month).
days = [d for d in range(1, 29) if d not in (3, 10, 17, 24)]
notes = 0
while notes < int(total * share["note"]):
    team, year, month, day = R.choice(TEAMS), R.choice([2025, 2026]), R.randrange(1, 13), R.choice(days)
    date = f"{year}-{month:02d}-{day:02d}"
    owner = R.choice(people)
    body = (f"Weekly {team} team sync on {MONTHS[month - 1]} {day}, {year}.\n\n## Discussion\n\n{prose(10)}\n\n"
            f"On the {R.choice(TOPICS)}, the team decided to {R.choice(DECISIONS)}. {owner['name']} owns the follow-up.\n\n"
            f"## Other notes\n\n{prose(8)}\n\n## Action items\n\n" + "\n".join(f"- {sentence()}" for _ in range(5)))
    if add_page(f"{team} sync {date}", "note", body):
        notes += 1

DOCS = ["handbook", "policy", "playbook", "runbook", "postmortem", "strategy memo", "design doc",
  "board update", "quarterly review", "RFC", "onboarding guide", "architecture overview"]
for i in range(int(total * share["long"])):
    title = f"{R.choice(TEAMS)} {R.choice(DOCS)} {R.choice(['v1', 'v2', 'draft', 'final', '2025', '2026'])} #{i + 1}"
    sections = [f"## {R.choice(['Context', 'Goals', 'Non-goals', 'Risks', 'Timeline', 'Open questions', 'Decision', 'Appendix'])} {s + 1}\n\n{prose(R.randrange(8, 14))}" for s in range(R.randrange(10, 18))]
    add_page(title, "note", "\n\n".join(sections))

os.makedirs(out, exist_ok=True)
with open(os.path.join(out, f"{name}.yml"), "w") as f:
    yaml.safe_dump(pages, f, sort_keys=False, allow_unicode=True, width=10000)
words = sum(len(p["content"].split()) for p in pages)
print(f"{name}: {len(pages)} pages, {words} words (~{words // 150} chunks)", file=sys.stderr)
