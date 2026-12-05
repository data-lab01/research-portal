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
