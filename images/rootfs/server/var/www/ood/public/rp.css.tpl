/* Research Computing Portal: a lighter, friendlier dashboard (#1d4f91 is replaced with BRAND_COLOUR) */
body { background: #f6f8fb; }
.rp-welcome { display: flex; align-items: center; gap: 16px; margin: 8px 0 18px; }
.rp-welcome img { height: 52px; width: auto; }
.rp-welcome h1 { font-size: 1.6rem; font-weight: 650; margin: 0; color: #1d2733; }
.rp-welcome .lead { font-size: 1rem; color: #4a5562; margin: 2px 0 0; }

/* app tiles */
.app-launcher { border-radius: 14px; box-shadow: 0 1px 3px rgba(16,24,40,.08); background: #fff;
  transition: box-shadow .15s, transform .15s; }
.app-launcher .launcher-click { border: 1px solid #e3e8ee; border-radius: 14px; color: #1d2733; padding: 18px 8px 10px; }
.app-launcher-hover:hover, .app-launcher-hover:focus-within { transform: translateY(-2px);
  box-shadow: 0 10px 24px rgba(16,24,40,.12); }
.app-launcher-hover:hover .launcher-click { border-color: #1d4f91; }
.app-launcher .app-icon, .app-launcher i.fa, .app-launcher i.fas, .app-launcher svg { color: #1d4f91; font-size: 52px; height: 64px; }
.app-launcher .app-title { font-weight: 600; margin-top: 10px; }
.app-launcher .text-muted { display: none; }
.apps-section-header-blue { background: none !important; color: #1d2733 !important; border-bottom: 2px solid #1d4f91; }

/* cards and widgets */
.card { border-radius: 12px; border-color: #e3e8ee; }
.card-header { background: #fff; font-weight: 600; }
.btn-primary { background-color: #1d4f91; border-color: #1d4f91; }
.btn-primary:hover { background-color: #1d4f91; border-color: #1d4f91; filter: brightness(1.12); }

/* ---- Administration page and storage bars ---- */
.rp-bar { height: 7px; border-radius: 99px; background: #e8edf2; overflow: hidden; margin: 4px 0 2px; }
.rp-bar span { display: block; height: 100%; border-radius: 99px; background: #1d4f91; }
.rp-bar--warn span { background: #d99a06; }
.rp-bar--bad span { background: #c62f2f; }
.rp-admin .card { border-radius: 12px; border-color: #e3e8ee; box-shadow: 0 1px 2px rgba(16,24,40,.04); }
.rp-admin .card-header { background: #fff; border-bottom-color: #edf0f4; }
.rp-admin .table th { font-size: 12px; text-transform: uppercase; letter-spacing: .4px; color: #6a7584; font-weight: 600; }
.rp-kpi { background: #fff; border: 1px solid #e3e8ee; border-radius: 12px; padding: 14px 16px; height: 100%;
  box-shadow: 0 1px 2px rgba(16,24,40,.04); }
.rp-kpi__t { font-size: 12px; text-transform: uppercase; letter-spacing: .4px; color: #6a7584; font-weight: 600; }
.rp-kpi__v { font-size: 24px; font-weight: 700; color: #16202b; margin: 4px 0 2px; white-space: nowrap; }
.rp-kpi__s { font-size: 12.5px; color: #6a7584; }
.rp-chart { display: flex; align-items: flex-end; gap: 4px; height: 160px; padding-bottom: 18px; }
.rp-chart__col { flex: 1; height: 100%; display: flex; flex-direction: column; justify-content: flex-end; position: relative; }
.rp-chart__col span { display: block; min-height: 2px; border-radius: 4px 4px 0 0; background: #1d4f91; opacity: .85; }
.rp-chart__col:hover span { opacity: 1; }
.rp-chart__col em { position: absolute; bottom: -18px; left: 0; right: 0; text-align: center; font-size: 10px;
  font-style: normal; color: #8a94a1; }
.rp-chart__col:nth-child(odd) em { visibility: hidden; }

/* ---- top menu: icons only (with tooltips) until there is room for the labels on one line ---- */
.navbar .nav-link { white-space: nowrap; }
@media (min-width: 1400px) and (max-width: 1799.98px) { .navbar .nav-link .d-xxl-inline { display: none !important; } }
