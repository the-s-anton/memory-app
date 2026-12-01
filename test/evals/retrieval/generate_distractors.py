import random, yaml, sys

rng = random.Random(42)

FIRST = "Aisha Ben Carla Diego Eva Farid Greta Hugo Ines Jonas Kenji Lara Mateo Nadia Omar Paula Quentin Rosa Stefan Tara Umar Vera Wes Yara Zoe Anil Bruno Chloe Dmitri Elif Felix Gita Hana Ivan Julia Kofi Lena Marco Nora Oscar".split()
LAST = "Adeyemi Bauer Costa Dubois Eriksen Fischer Gomez Haddad Ito Jensen Kowalski Lindqvist Moreau Novak Oliveira Petrov Quinn Rossi Schmidt Tanaka Ueda Varga Wagner Xu Yilmaz Zimmer Alvarez Brandt Castillo Dahl".split()
ROLES = ["account executive", "backend engineer", "frontend engineer", "product designer", "support engineer", "customer success manager", "data analyst", "recruiter", "office manager", "product manager", "QA engineer", "site reliability engineer", "marketing lead", "partnerships manager", "legal counsel"]
CITIES = ["Porto", "Berlin", "Madrid", "Warsaw", "Dublin", "Rotterdam", "Lyon", "Milan", "Copenhagen", "Austin", "Montreal", "Nairobi"]
PREFS = ["prefers short video walkthroughs over long documents", "likes decisions written down before meetings", "answers chat quickly but email slowly", "keeps Fridays free of meetings", "wants agendas a day ahead", "prefers to pair on tricky problems", "likes weekly one-to-ones on Wednesdays"]
COMPANY_A = "North Ridge Coastal Granite Silverline Redwood Summit Lakeside Ironclad Polar Meridian Crescent Atlas Vector Falcon Emerald Horizon Pioneer Sterling Orchid Beacon Cobalt Delta Maple Quarry Riverside Sunrise Tidal Union Valley Willow".split()
COMPANY_B = ["Freight", "Logistics", "Cargo", "Trucking", "Distribution", "Supply", "Retail", "Foods", "Pharma", "Marine", "Rail", "Couriers"]
INDUSTRY = {"Freight": "freight forwarder", "Logistics": "third-party logistics provider", "Cargo": "air cargo handler", "Trucking": "trucking company", "Distribution": "wholesale distributor", "Supply": "industrial supplier", "Retail": "retail chain", "Foods": "food distributor", "Pharma": "pharmaceutical distributor", "Marine": "port operator", "Rail": "rail freight operator", "Couriers": "same-day courier network"}
INCIDENTS = [
    "their webhook endpoint returned errors for two days and they missed status updates until we replayed the events",
    "dashboards loaded slowly at quarter end and they asked for a faster export",
    "an invoice was sent to the wrong billing contact and payment was delayed by a month",
    "their admin removed all users by mistake and support restored the accounts from the audit log",
    "a carrier changed its tracking format and shipments showed as unknown for a weekend",
    "they disputed overage charges after a seasonal spike in shipments",
]
REQUESTS = ["a bulk import from spreadsheets", "a customs document field on shipments", "an API for invoices", "per-warehouse permissions", "a Spanish translation of the interface", "longer data history in reports", "a Microsoft Teams notification channel", "two-factor authentication enforcement for all users"]
VENDORS = [
    ("Logscope", "log search", "keeps logs for 14 days on our plan"),
    ("Pagerly", "incident paging", "routes alerts to the on-call engineer's phone"),
    ("Mailfern", "transactional email", "sends sign-in links and notifications"),
    ("Buildkite Lite", "continuous integration", "runs the test suite on every push"),
    ("Statusbird", "status page", "hosts the public status page"),
    ("Docuvault", "contract signing", "stores signed customer contracts"),
    ("Payroo", "payroll", "pays staff in Portugal and Germany"),
    ("Cloudgrid", "cloud hosting", "hosts the product in Frankfurt and Virginia"),
    ("Tracelight", "application performance monitoring", "was evaluated in 2026 but not bought because of price"),
    ("Hirepath", "applicant tracking", "manages job postings and interview feedback"),
]
MEETINGS = [
    ("Weekly ops sync", [
        "Support volume was {n} tickets, {d} percent fewer than the week before.",
        "The warehouse team asked for a second shift of support coverage during the holiday peak.",
        "Agreed to move the carrier status check from hourly to every ten minutes.",
        "Cloud costs for the month are tracking {d} percent above forecast because of a load test that was left running.",
        "The status page incident from Tuesday needs a postmortem by Friday.",
    ]),
    ("Sales pipeline review", [
        "The pipeline for next quarter is {k} thousand dollars across {n} opportunities.",
        "Two deals slipped because procurement asked for a security questionnaire.",
        "Discounts above 15 percent need approval from the Head of Sales.",
        "The new demo environment cut the average sales cycle by {d} days.",
        "A competitor offered free onboarding to win a deal in Spain.",
    ]),
    ("Design review", [
        "Reviewed the new shipment timeline view; contrast on status chips needs work.",
        "Agreed to keep tables dense for power users and add a comfortable mode later.",
        "The empty state for new accounts should link to the import guide.",
        "Usability tests with {n} customers showed the filter bar is hard to find.",
        "Icons will come from one set; the custom carrier logos stay.",
    ]),
    ("Customer advisory board", [
        "{n} customers attended; the most requested feature was better exception alerts.",
        "Customers asked for a shared roadmap page with expected dates.",
        "Several customers said onboarding takes too long without a dedicated contact.",
        "One customer wants an on-premise version for a government contract.",
        "Feedback on pricing was mixed; smaller customers worry about usage-based bills.",
    ]),
    ("Engineering all-hands", [
        "The test suite now runs in {n} minutes after splitting it across machines.",
        "We retired the old job queue; all background work runs on the new one.",
        "Reminder that the staging database is reset every Sunday night.",
        "The team voted to try a quiet hours experiment on Wednesday afternoons.",
        "Two engineers will rotate onto the integrations team next quarter.",
    ]),
]
TOPICS = [
    ("Expense policy", "Submit expenses within 30 days with a receipt. Software purchases under 200 euros a year need only a manager's approval; anything above goes through finance. Home office equipment is reimbursed up to 500 euros every two years."),
    ("Parental leave", "Parents get 20 weeks of fully paid leave, which can be split into two blocks within the child's first year. Tell your manager at least two months ahead when you can."),
    ("Holiday calendar", "The company follows Portuguese public holidays for the Lisbon office and local holidays elsewhere. Everyone also gets the week between Christmas and New Year off, on top of 25 vacation days."),
    ("Brand guidelines", "Use the dark blue logo on light backgrounds and the white logo on photos. Product screenshots must use the demo account, never real customer data."),
    ("Onboarding checklist", "New hires get their laptop on day one, shadow support in week one, and ship a small change to production in week two. Their buddy checks in daily for the first two weeks."),
    ("Interview guidelines", "Interviewers submit written feedback within 24 hours and before reading anyone else's. Take-home exercises are paid and should take no more than three hours."),
    ("Customer onboarding playbook", "Kickoff call in week one, data import in week two, carrier connections in week three, and a training session before go-live. Large accounts get a named onboarding manager."),
    ("Carrier integrations", "We connect to 46 carriers. Most send status updates by API; nine still send daily files over SFTP. New carriers take about three weeks to add."),
    ("Support macros", "Saved replies live in the ticketing system. Never promise a delivery date for a feature; link to the public roadmap instead."),
    ("Remote work policy", "Everyone can work remotely from any country where we have an entity. Working from another country for more than four weeks a year needs approval from people operations."),
    ("Security awareness training", "Every employee completes phishing training when they join and once a year after that. Report suspicious emails with the report button rather than forwarding them."),
    ("Performance reviews", "Reviews happen twice a year, in March and September. Calibration sessions keep ratings consistent across teams."),
]
PROJECTS = [
    ("Project Beacon", "rebuilds billing on a new invoicing engine so usage-based plans can be charged correctly"),
    ("Project Comet", "redesigns the shipment timeline and exception alerts"),
    ("Project Harbor", "adds customs documents and duty calculations for cross-border shipments"),
    ("Reporting rebuild", "replaces the old report builder with saved views and scheduled exports"),
    ("Carrier status v2", "moves carrier status polling to event-driven updates"),
    ("Offsite 2025", None),
]
PROJECT_SECTIONS = [
    ("Goals", ["Reduce manual work for operations teams by {d} percent.", "Ship a first version to five design partners.", "Keep the existing behavior available behind a setting until customers have moved.", "Measure success by weekly active users of the new feature."]),
    ("Timeline", ["Discovery finished in {m}.", "A private beta starts in {m2}.", "General availability is planned for {m3}.", "The old version will be removed three months after general availability."]),
    ("Team", ["{p1} leads the project.", "{p2} owns the design.", "Two backend engineers and one frontend engineer work on it full time.", "Support will be trained a month before launch."]),
    ("Risks", ["Customers with custom integrations may need changes on their side.", "The estimate assumes no new carrier formats.", "Load testing has only covered half the expected peak volume.", "Translations for the new screens are not budgeted yet."]),
    ("Decisions", ["We will not support the legacy CSV format in the new version.", "Feature flags control the rollout per account.", "Data migrations run during the weekend maintenance window.", "Pricing for the new feature will be decided separately."]),
    ("Open questions", ["Whether to charge extra for the advanced options.", "Who owns the feature after launch.", "How to communicate the change to smaller customers.", "Whether the mobile web view is needed at launch."]),
]
MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]

def an(w):
    return ('an ' if w[0] in 'aeiou' else 'a ') + w

used_names = set()
def person():
    while True:
        n = f"{rng.choice(FIRST)} {rng.choice(LAST)}"
        if n not in used_names:
            used_names.add(n)
            return n

pages = []
def fill(s):
    return s.format(n=rng.randint(12, 480), d=rng.randint(3, 40), k=rng.randint(200, 1900),
                    m=rng.choice(MONTHS) + " 2026", m2=rng.choice(MONTHS) + " 2027", m3=rng.choice(MONTHS) + " 2027",
                    p1=person(), p2=person())

for _ in range(45):
    name = person()
    role = rng.choice(ROLES)
    pages.append({"title": name, "kind": "person", "aliases": [],
        "content": f"{name} is {an(role)} based in {rng.choice(CITIES)}, who joined in {rng.choice(MONTHS)} {rng.randint(2019, 2026)}. "
                   f"Before joining, {name.split()[0]} worked as {an(rng.choice(ROLES))} at {an(rng.choice(list(INDUSTRY.values())))}. {name.split()[0]} {rng.choice(PREFS)}.\n"})

companies = set()
for _ in range(40):
    while True:
        a, b = rng.choice(COMPANY_A), rng.choice(COMPANY_B)
        if (a, b) not in companies:
            companies.add((a, b)); break
    title = f"{a} {b}"
    arr = rng.randint(18, 240)
    notice = rng.choice([30, 60, 90, 120])
    terms = rng.choice([15, 30, 45, 60])
    contact = person()
    content = (f"{title} is {an(INDUSTRY[b])} using the product to track shipments across {rng.randint(2, 30)} sites.\n\n"
               f"## Contract\n\n- {rng.choice([1, 2, 3])}-year agreement worth {arr} thousand dollars a year.\n"
               f"- Renews on {rng.choice(MONTHS)} {rng.randint(1, 28)}, {rng.choice([2027, 2028])}; either side can cancel with {notice} days' written notice.\n"
               f"- Paid by {rng.choice(['card', 'wire transfer', 'direct debit'])} on net {terms} terms.\n\n"
               f"## People\n\n- {contact}, {rng.choice(['Head of Operations', 'IT Director', 'Logistics Manager', 'COO'])}, is the main contact.\n\n"
               f"## History\n\nIn {rng.choice(MONTHS)} 2026 {rng.choice(INCIDENTS)}.\n\n"
               f"## Requests\n\n- {rng.choice(REQUESTS)}\n- {rng.choice(REQUESTS)}\n")
    pages.append({"title": title, "kind": "company", "aliases": [], "content": content})

for vendor, category, note in VENDORS:
    pages.append({"title": vendor, "kind": "company", "aliases": [],
        "content": f"{vendor} is our {category} vendor; it {note}. The contract renews every {rng.choice(MONTHS)} and costs {rng.randint(2, 60)} thousand dollars a year. {person()} owns the account.\n"})

for _ in range(30):
    title, lines = rng.choice(MEETINGS)
    date = f"2026-{rng.randint(1, 11):02d}-{rng.randint(1, 28):02d}"
    chosen = rng.sample(lines, 4)
    pages.append({"title": f"{title} {date}", "kind": "note", "aliases": [],
        "content": f"Attendees: {person()}, {person()}, {person()}.\n\n" + "\n".join(f"- {fill(l)}" for l in chosen) + "\n"})

for title, text in TOPICS:
    pages.append({"title": title, "kind": "topic", "aliases": [], "content": text + "\n"})

for title, goal in PROJECTS:
    if goal is None:
        content = ("Notes from the 2025 planning offsite in Porto. The group set the 2026 infrastructure budget at 330 thousand dollars and agreed to hire four engineers. "
                   "The mobile app was moved to 2026. Customer success asked for a health score, which Maria designed later that year. "
                   "Bugsnare was renewed for one more year. Pricing stayed per seat.\n")
        pages.append({"title": title, "kind": "note", "aliases": ["Porto offsite"], "content": content})
        continue
    parts = [f"{title} {goal}.\n"]
    for heading, lines in PROJECT_SECTIONS:
        parts.append(f"## {heading}\n\n" + " ".join(fill(l) for l in rng.sample(lines, 3)) + " " +
                     " ".join(fill(l) for l in rng.sample(lines, 2)) + "\n")
    pages.append({"title": title, "kind": "project", "aliases": [], "content": "\n".join(parts)})

class Literal(str): pass
yaml.add_representer(Literal, lambda d, v: d.represent_scalar("tag:yaml.org,2002:str", v, style="|"))
for p in pages:
    p["content"] = Literal(p["content"])
sys.stdout.write("# Generated distractor pages (seeded), so the eval has realistic noise and near-misses.\n")
yaml.dump(pages, sys.stdout, sort_keys=False, allow_unicode=True, width=1000)
