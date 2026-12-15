
/* =========================================================
   NAYORA ADMIN PANEL
   Supabase Connection
========================================================= */

const SUPABASE_URL =
  "https://cqzzrxeukcxkstdxfeiy.supabase.co";

const SUPABASE_PUBLISHABLE_KEY =
  "sb_publishable_forJiulthVcRmNGHfQUO1g_1DkiL3pq";

const supabaseClient = window.supabase.createClient(
  SUPABASE_URL,
  SUPABASE_PUBLISHABLE_KEY
);

/* =========================================================
   ELEMENT HTML
========================================================= */

const $ = (id) => document.getElementById(id);

const pageContent = $("pageContent");
const pageTitle = $("pageTitle");
const pageDescription = $("pageDescription");
const breadcrumbTitle = $("breadcrumbTitle");
const approvalBadge = $("approvalBadge");
const toast = $("toast");

const loginPage = $("loginPage");
const adminApp = $("adminApp");
const loginForm = $("loginForm");
const loginMessage = $("loginMessage");
const loginButton = $("loginBtn");

let currentPage = "dashboard";
let currentAdmin = null;
let isLoading = false;

let profiles = [];
let buyers = [];
let sellers = [];
let products = [];
let orders = [];
let complaints = [];
let commissions = [];
let settlements = [];

/* =========================================================
   INFORMASI HALAMAN
========================================================= */

const pageInfo = {
  dashboard: [
    "Dashboard",
    "Pantau aktivitas marketplace NAYORA."
  ],
  approvals: [
    "Persetujuan Penjual",
    "Periksa pendaftaran sebelum penjual dapat berjualan."
  ],
  buyers: [
    "Data Pembeli",
    "Daftar akun pembeli yang terdaftar."
  ],
  sellers: [
    "Data Penjual",
    "Daftar penjual beserta status pendaftaran."
  ],
  products: [
    "Manajemen Produk",
    "Pantau produk yang tersedia di marketplace."
  ],
  orders: [
    "Manajemen Pesanan",
    "Pantau transaksi dan pesanan COD."
  ],
  complaints: [
    "Pengaduan",
    "Periksa dan tangani laporan dari pengguna."
  ],
  reports: [
    "Laporan Platform",
    "Ringkasan transaksi, subtotal produk, dan ongkir."
  ],
  revenue: [
    "Pendapatan Platform",
    "Pantau pendapatan biaya layanan NAYORA sebesar 3%."
  ],
  settlements: [
    "Setoran Biaya Layanan",
    "Catat pembayaran biaya layanan dari penjual."
  ]
};

/* =========================================================
   UTILITAS
========================================================= */

function escapeHTML(value) {
  return String(value ?? "").replace(/[&<>"']/g, char => ({
    "&": "&amp;",
    "<": "&lt;",
    ">": "&gt;",
    '"': "&quot;",
    "'": "&#39;"
  })[char]);
}

function rupiah(value) {
  return new Intl.NumberFormat("id-ID", {
    style: "currency",
    currency: "IDR",
    maximumFractionDigits: 0
  }).format(Number(value) || 0);
}

function initials(name) {
  return String(name || "Pengguna")
    .trim()
    .split(/\s+/)
    .slice(0, 2)
    .map(part => part[0] || "")
    .join("")
    .toUpperCase();
}

function formatDate(value) {
  if (!value) return "-";

  const date = new Date(value);

  if (Number.isNaN(date.getTime())) return "-";

  return new Intl.DateTimeFormat("id-ID", {
    day: "numeric",
    month: "short",
    year: "numeric"
  }).format(date);
}

function formatDateTime(value) {
  if (!value) return "-";

  const date = new Date(value);

  if (Number.isNaN(date.getTime())) return "-";

  return new Intl.DateTimeFormat("id-ID", {
    dateStyle: "medium",
    timeStyle: "short"
  }).format(date);
}

function showToast(message) {
  if (!toast) {
    console.log(message);
    return;
  }

  toast.textContent = message;
  toast.classList.add("show");

  clearTimeout(showToast.timer);

  showToast.timer = setTimeout(() => {
    toast.classList.remove("show");
  }, 3000);
}

function showLoading(message = "Memuat data...") {
  pageContent.innerHTML = `
    <section class="panel">
      <div class="empty-state">${escapeHTML(message)}</div>
    </section>`;
}
function renderLucideIcons() {
  if (window.lucide) {
    lucide.createIcons();
  }
}

function emptyRow(columns, message = "Belum ada data.") {
  return `
    <tr>
      <td colspan="${columns}" class="empty-state">
        ${escapeHTML(message)}
      </td>
    </tr>`;
}

function personCell(name, email) {
  return `
    <div class="person-cell">
      <div class="person-avatar">
        ${escapeHTML(initials(name))}
      </div>
      <div class="person-details">
        <strong>${escapeHTML(name || "Tanpa nama")}</strong>
        <span>${escapeHTML(email || "-")}</span>
      </div>
    </div>`;
}

function statusBadge(status) {
  const value = String(status || "").toLowerCase();

  let label = status || "Tidak diketahui";
  let className = "status-pending";

  if ([
    "approved",
    "disetujui",
    "completed",
    "selesai",
    "paid",
    "resolved",
    "in_review",
    "confirmed",
    "processing",
    "shipped"
  ].includes(value)) {
    className = "status-approved";
  } else if ([
    "rejected",
    "ditolak",
    "cancelled",
    "dibatalkan"
  ].includes(value)) {
    className = "status-rejected";
  }

  const labels = {
    pending: "Menunggu",
    approved: "Disetujui",
    rejected: "Ditolak",
    completed: "Selesai",
    cancelled: "Dibatalkan",
    confirmed: "Dikonfirmasi",
    processing: "Diproses",
    shipped: "Dalam Pengiriman",
    unpaid: "Belum Disetorkan",
    paid: "Sudah Disetorkan",
    new: "Baru",
    in_review: "Sedang Ditinjau",
    resolved: "Selesai",
    rejected_complaint: "Ditolak"
  };

  label = labels[value] || label;

  return `
    <span class="status ${className}">
      ${escapeHTML(label)}
    </span>`;
}

function statCard(title, number, icon, note) {
  return `
    <article class="stat-card">
      <div class="stat-top">
        <span class="stat-title">${escapeHTML(title)}</span>
        <span class="stat-icon">${icon}</span>
      </div>
      <div class="stat-number">${number}</div>
      <div class="stat-note">${escapeHTML(note)}</div>
    </article>`;
}

function getSellerStatus(profile) {
  const status = String(profile.seller_status || "").toLowerCase();

  if (status === "approved") return "Disetujui";
  if (status === "rejected") return "Ditolak";

  return "Menunggu";
}

function getPendingCount() {
  return sellers.filter(s => s.status === "Menunggu").length;
}

function updateApprovalBadge() {
  if (!approvalBadge) return;

  const count = getPendingCount();

  approvalBadge.textContent = count;
  approvalBadge.style.display =
    count > 0 ? "inline-block" : "none";
}

/* =========================================================
   AUTENTIKASI ADMIN
========================================================= */

function showLogin(message = "") {
  loginPage.hidden = false;
  adminApp.hidden = true;

  if (loginMessage) {
    loginMessage.textContent = message;
  }
}

function showAdmin() {
  loginPage.hidden = true;
  adminApp.hidden = false;

  if (loginMessage) {
    loginMessage.textContent = "";
  }
}

async function verifyAdmin() {
  const { data, error } =
    await supabaseClient.auth.getSession();

  if (error) {
    console.error(error);
    showLogin("Gagal memeriksa sesi login.");
    return false;
  }

  const user = data.session?.user;

  if (!user) {
    showLogin();
    return false;
  }

  const { data: profile, error: profileError } =
    await supabaseClient
      .from("profiles")
      .select("id, nama, email, role")
      .eq("id", user.id)
      .maybeSingle();

  if (profileError) {
    console.error(profileError);
    showLogin("Profil Admin tidak dapat dibaca.");
    return false;
  }

  if (!profile || profile.role !== "admin") {
    await supabaseClient.auth.signOut();
    showLogin("Akun ini tidak memiliki akses Admin.");
    return false;
  }

  currentAdmin = profile;

  if ($("adminName")) {
    $("adminName").textContent =
      profile.nama || "Administrator";
  }

  if ($("adminEmailLabel")) {
    $("adminEmailLabel").textContent =
      profile.email || user.email || "";
  }

  showAdmin();

  const loaded = await loadAllData();

  if (!loaded) {
    showToast("Sebagian data gagal dimuat. Periksa Console.");
  }

  return true;
}

/* =========================================================
   LOGIN
========================================================= */

loginForm?.addEventListener("submit", async event => {
  event.preventDefault();

  const email = $("adminEmail").value.trim();
  const password = $("adminPassword").value;

  loginButton.disabled = true;
  loginMessage.textContent = "";

  try {
    const { error } =
      await supabaseClient.auth.signInWithPassword({
        email,
        password
      });

    if (error) {
  console.error("DETAIL ERROR SETORAN:", error);
  showToast("Gagal menyimpan: " + error.message);
  return;
}

console.log("HASIL RPC SETORAN:", data);

    const allowed = await verifyAdmin();

    if (allowed) {
      renderPage("dashboard");
      showToast("Login Admin NAYORA berhasil.");
    }
  } catch (error) {
    console.error(error);
    showLogin(error.message || "Login gagal.");
  } finally {
    loginButton.disabled = false;
  }
});

/* =========================================================
   MEMUAT PROFILES
========================================================= */

async function loadProfiles() {
  const { data, error } = await supabaseClient
    .from("profiles")
    .select("id, nama, email, role, seller_status, created_at")
    .order("created_at", { ascending: false });

  if (error) {
    console.error("Profiles:", error);
    return false;
  }

  profiles = data || [];

  buyers = profiles
    .filter(p => p.role === "buyer")
    .map(p => ({
      id: p.id,
      name: p.nama || "Tanpa nama",
      email: p.email || "",
      date: formatDate(p.created_at)
    }));

  sellers = profiles
    .filter(p => p.role === "seller")
    .map(p => ({
      id: p.id,
      name: p.nama || "Tanpa nama",
      email: p.email || "",
      date: formatDate(p.created_at),
      status: getSellerStatus(p)
    }));

  updateApprovalBadge();

  return true;
}

/* =========================================================
   MEMUAT PRODUCTS
========================================================= */

async function loadProducts() {
  const { data, error } = await supabaseClient
    .from("products")
    .select(`
      id,
      seller_id,
      nama_produk,
      kategori,
      harga,
      stok,
      foto_url,
      created_at
    `)
    .order("created_at", { ascending: false });

  if (error) {
    console.error("Products:", error);
    return false;
  }

  products = (data || []).map(product => {
    const seller = sellers.find(
      s => s.id === product.seller_id
    );

    return {
      ...product,
      seller_name: seller?.name || "Penjual tidak ditemukan"
    };
  });

  return true;
}

/* =========================================================
   MEMUAT ORDERS
========================================================= */

async function loadOrders() {
  const { data, error } = await supabaseClient
    .from("orders")
    .select(`
      id,
      buyer_id,
      seller_id,
      buyer_name,
      delivery_address,
      total_amount,
      subtotal_amount,
      shipping_cost,
      commission_rate,
      commission_amount,
      seller_amount,
      payment_method,
      payment_status,
      status,
      items,
      created_at
    `)
    .order("created_at", { ascending: false });

  if (error) {
    console.error("Orders:", error);
    return false;
  }

  orders = (data || []).map(order => {
    const items = Array.isArray(order.items)
      ? order.items
      : [];

    const productNames = items
      .map(item => item.name || item.nama_produk || "Produk")
      .join(", ");

    return {
      ...order,
      product_names: productNames || "-",
      buyer_display:
        order.buyer_name ||
        buyers.find(b => b.id === order.buyer_id)?.name ||
        "Pembeli",
      seller_display:
        sellers.find(s => s.id === order.seller_id)?.name ||
        "Penjual"
    };
  });

  return true;
}

/* =========================================================
   MEMUAT PENGADUAN
========================================================= */

async function loadComplaints() {
  const { data, error } = await supabaseClient
    .from("complaints")
    .select(`
      id,
      order_id,
      reporter_id,
      reporter_role,
      seller_id,
      category,
      subject,
      description,
      status,
      admin_note,
      handled_by,
      handled_at,
      created_at,
      updated_at
    `)
    .order("created_at", { ascending: false });

  if (error) {
    console.error("Complaints:", error);
    return false;
  }

  complaints = (data || []).map(item => {
    const reporter = profiles.find(
      p => p.id === item.reporter_id
    );

    return {
      ...item,
      reporter_name: reporter?.nama || "Pengguna",
      reporter_email: reporter?.email || "-"
    };
  });

  return true;
}

/* =========================================================
   MEMUAT PENDAPATAN PLATFORM
========================================================= */

async function loadCommissions() {
  const { data, error } = await supabaseClient
    .from("seller_commissions")
    .select(`
      id,
      order_id,
      seller_id,
      subtotal_amount,
      commission_rate,
      commission_amount,
      period_month,
      settlement_id,
      status,
      created_at
    `)
    .order("created_at", { ascending: false });

  if (error) {
    console.error("Seller commissions:", error);
    return false;
  }

  commissions = (data || []).map(item => {
    const seller = sellers.find(
      s => s.id === item.seller_id
    );

    return {
      ...item,
      seller_name: seller?.name || "Penjual"
    };
  });

  return true;
}

/* =========================================================
   MEMUAT RIWAYAT SETORAN
========================================================= */

async function loadSettlements() {
  const { data, error } = await supabaseClient
    .from("seller_commission_settlements")
    .select(`
      id,
      seller_id,
      amount,
      commission_count,
      payment_reference,
      notes,
      received_at,
      recorded_by,
      created_at
    `)
    .order("received_at", { ascending: false });

  if (error) {
    console.error("Settlements:", error);
    return false;
  }

  settlements = (data || []).map(item => {
    const seller = sellers.find(
      s => s.id === item.seller_id
    );

    return {
      ...item,
      seller_name: seller?.name || "Penjual"
    };
  });

  return true;
}

/* =========================================================
   MEMUAT SEMUA DATA
========================================================= */

async function loadAllData() {
  if (isLoading) return false;

  isLoading = true;

  try {
    const resultProfiles = await loadProfiles();
    if (!resultProfiles) return false;

    const results = await Promise.all([
      loadProducts(),
      loadOrders(),
      loadComplaints(),
      loadCommissions(),
      loadSettlements()
    ]);

    console.log("Data NAYORA berhasil diperiksa:", {
      buyers: buyers.length,
      sellers: sellers.length,
      products: products.length,
      orders: orders.length,
      complaints: complaints.length,
      commissions: commissions.length,
      settlements: settlements.length
    });

    return results.every(Boolean);
  } finally {
    isLoading = false;
  }
}

/* =========================================================
   DASHBOARD
========================================================= */

function renderDashboard() {
  const approved = sellers.filter(
    s => s.status === "Disetujui"
  ).length;

  const pending = getPendingCount();

  const newComplaints = complaints.filter(
    c => c.status === "new"
  ).length;

  const unpaid = commissions
    .filter(c => c.status === "unpaid")
    .reduce((sum, c) => sum + Number(c.commission_amount || 0), 0);

  pageContent.innerHTML = `
    <div class="stats-grid">

      ${statCard(
        "Total Pembeli",
        buyers.length,
        "♙",
        "Akun pembeli"
      )}

      ${statCard(
        "Penjual Disetujui",
        approved,
        "♧",
        "Penjual aktif"
      )}

      ${statCard(
        "Total Produk",
        products.length,
        "▣",
        "Produk terdaftar"
      )}

      ${statCard(
        "Total Pesanan",
        orders.length,
        "▤",
        "Seluruh pesanan"
      )}

      ${statCard(
        "Pengaduan Baru",
        newComplaints,
        "!",
        "Perlu diperiksa"
      )}

      ${statCard(
        "Biaya Layanan Belum Disetor",
        rupiah(unpaid),
        "Rp",
        "Tagihan kepada penjual"
      )}

    </div>

    <div class="quick-grid">
      <div class="quick-card">
        <h3>Persetujuan Penjual</h3>
        <p>${pending} pendaftaran menunggu pemeriksaan.</p>
        <button class="btn btn-primary" data-page="approvals">
          Periksa Penjual
        </button>
      </div>

      <div class="quick-card">
        <h3>Pengaduan Pengguna</h3>
        <p>${newComplaints} pengaduan baru perlu diperiksa.</p>
        <button class="btn btn-light" data-page="complaints">
          Buka Pengaduan
        </button>
      </div>

      <div class="quick-card">
        <h3>Pendapatan Platform</h3>
        <p>Pantau biaya layanan sebesar 3% dari subtotal produk.</p>
        <button class="btn btn-light" data-page="revenue">
          Lihat Pendapatan
        </button>
      </div>
    </div>

    <section class="panel">
      <div class="panel-header">
        <div>
          <h2>Pendaftaran Penjual Terbaru</h2>
          <p>Penjual yang masih menunggu persetujuan.</p>
        </div>
        <button class="btn btn-primary" data-page="approvals">
          Lihat Semua
        </button>
      </div>

      <div class="table-wrap">
        <table>
          <thead>
            <tr>
              <th>PENJUAL</th>
              <th>TANGGAL</th>
              <th>STATUS</th>
            </tr>
          </thead>
          <tbody>
            ${
              sellers
                .filter(s => s.status === "Menunggu")
                .slice(0, 5)
                .map(s => `
                  <tr>
                    <td>${personCell(s.name, s.email)}</td>
                    <td>${escapeHTML(s.date)}</td>
                    <td>${statusBadge(s.status)}</td>
                  </tr>
                `).join("") || emptyRow(3)
            }
          </tbody>
        </table>
      </div>
    </section>`;
}

/* =========================================================
   PERSETUJUAN PENJUAL
========================================================= */

function renderApprovals() {
  pageContent.innerHTML = `
    <section class="panel">
      <div class="panel-header">
        <div>
          <h2>Daftar Pendaftaran Penjual</h2>
          <p>Periksa dan tentukan status pendaftaran.</p>
        </div>
        <div class="panel-actions">
          <input id="sellerSearch"
            class="search-input"
            placeholder="Cari nama atau email...">
          <select id="sellerFilter" class="filter-select">
            <option value="Semua">Semua Status</option>
            <option value="Menunggu">Menunggu</option>
            <option value="Disetujui">Disetujui</option>
            <option value="Ditolak">Ditolak</option>
          </select>
        </div>
      </div>

      <div class="table-wrap">
        <table>
          <thead>
            <tr>
              <th>PENJUAL</th>
              <th>TANGGAL DAFTAR</th>
              <th>STATUS</th>
              <th>TINDAKAN</th>
            </tr>
          </thead>
          <tbody id="sellerTableBody"></tbody>
        </table>
      </div>
    </section>`;

  const search = $("sellerSearch");
  const filter = $("sellerFilter");

  function updateTable() {
    const query = search.value.toLowerCase().trim();

    const filtered = sellers.filter(s => {
      const text = `${s.name} ${s.email}`.toLowerCase();

      return text.includes(query) &&
        (filter.value === "Semua" || s.status === filter.value);
    });

    $("sellerTableBody").innerHTML =
      filtered.map(s => `
        <tr>
          <td>${personCell(s.name, s.email)}</td>
          <td>${escapeHTML(s.date)}</td>
          <td>${statusBadge(s.status)}</td>
          <td>
            ${
              s.status === "Menunggu"
                ? `
                  <div class="actions">
                    <button class="btn btn-success"
                      data-action="approve"
                      data-id="${escapeHTML(s.id)}">
                      Setujui
                    </button>
                    <button class="btn btn-danger"
                      data-action="reject"
                      data-id="${escapeHTML(s.id)}">
                      Tolak
                    </button>
                  </div>
                `
                : `<span class="stat-note">Tidak ada tindakan</span>`
            }
          </td>
        </tr>
      `).join("") || emptyRow(4, "Data tidak ditemukan.");
  }

  search.addEventListener("input", updateTable);
  filter.addEventListener("change", updateTable);
  updateTable();
}

/* =========================================================
   TABEL UMUM DAN PENCARIAN
========================================================= */

function renderSimpleTable(headers, rows, description) {
  return `
    <section class="panel">
      <div class="panel-header">
        <div>
          <h2>Daftar Data</h2>
          <p>${escapeHTML(description)}</p>
        </div>
        <input id="genericSearch"
          class="search-input"
          placeholder="Cari data...">
      </div>

      <div class="table-wrap">
        <table>
          <thead>
            <tr>
              ${headers.map(h => `<th>${escapeHTML(h)}</th>`).join("")}
            </tr>
          </thead>
          <tbody id="genericTableBody">
            ${
              rows.length
                ? rows.map(row => `
                    <tr>
                      ${row.map(cell => `<td>${cell}</td>`).join("")}
                    </tr>
                  `).join("")
                : emptyRow(headers.length)
            }
          </tbody>
        </table>
      </div>
    </section>`;
}

/* =========================================================
   DATA PENGADUAN
========================================================= */

function renderComplaints() {
  pageContent.innerHTML = `
    <section class="panel">
      <div class="panel-header">
        <div>
          <h2>Daftar Pengaduan</h2>
          <p>Periksa laporan dari pembeli dan penjual.</p>
        </div>
        <select id="complaintFilter" class="filter-select">
          <option value="Semua">Semua Status</option>
          <option value="new">Baru</option>
          <option value="in_review">Sedang Ditinjau</option>
          <option value="resolved">Selesai</option>
          <option value="rejected">Ditolak</option>
        </select>
      </div>

      <div class="table-wrap">
        <table>
          <thead>
            <tr>
              <th>PELAPOR</th>
              <th>KATEGORI</th>
              <th>SUBJEK</th>
              <th>TANGGAL</th>
              <th>STATUS</th>
              <th>DETAIL</th>
            </tr>
          </thead>
          <tbody id="complaintTableBody"></tbody>
        </table>
      </div>
    </section>

    <section class="panel" id="complaintDetail" hidden></section>`;

  const filter = $("complaintFilter");

  function updateTable() {
    const filtered = complaints.filter(c =>
      filter.value === "Semua" || c.status === filter.value
    );

    $("complaintTableBody").innerHTML =
      filtered.map(c => `
        <tr>
          <td>
            ${personCell(c.reporter_name, c.reporter_email)}
            <span class="stat-note">${escapeHTML(c.reporter_role)}</span>
          </td>
          <td>${escapeHTML(c.category)}</td>
          <td>${escapeHTML(c.subject)}</td>
          <td>${escapeHTML(formatDate(c.created_at))}</td>
          <td>${statusBadge(c.status)}</td>
          <td>
            <button class="btn btn-light"
              data-action="complaint-detail"
              data-id="${escapeHTML(c.id)}">
              Periksa
            </button>
          </td>
        </tr>
      `).join("") || emptyRow(6);
  }

  filter.addEventListener("change", updateTable);
  updateTable();
}

function showComplaintDetail(id) {
  const c = complaints.find(item => item.id === id);

  if (!c) return;

  const detail = $("complaintDetail");
  detail.hidden = false;

  detail.innerHTML = `
    <div class="panel-header">
      <div>
        <h2>Detail Pengaduan</h2>
        <p>${escapeHTML(c.subject)}</p>
      </div>
      ${statusBadge(c.status)}
    </div>

    <div class="form-group">
      <label>Nama Pelapor</label>
      <p>${escapeHTML(c.reporter_name)}</p>
    </div>

    <div class="form-group">
      <label>Jenis Pelapor</label>
      <p>${escapeHTML(c.reporter_role)}</p>
    </div>

    <div class="form-group">
      <label>Kategori</label>
      <p>${escapeHTML(c.category)}</p>
    </div>

    <div class="form-group">
      <label>Deskripsi Pengaduan</label>
      <p>${escapeHTML(c.description)}</p>
    </div>

    <div class="form-group">
      <label>ID Pesanan</label>
      <p>${escapeHTML(c.order_id || "-")}</p>
    </div>

    <div class="form-group">
      <label>Catatan Admin</label>
      <textarea id="complaintAdminNote"
        class="search-input"
        rows="4"
        placeholder="Tulis catatan penanganan...">${escapeHTML(c.admin_note || "")}</textarea>
    </div>

    <div class="panel-actions">
      <button class="btn btn-primary"
        data-action="complaint-update"
        data-id="${escapeHTML(c.id)}"
        data-status="in_review">
        Sedang Ditinjau
      </button>

      <button class="btn btn-success"
        data-action="complaint-update"
        data-id="${escapeHTML(c.id)}"
        data-status="resolved">
        Selesaikan
      </button>

      <button class="btn btn-danger"
        data-action="complaint-update"
        data-id="${escapeHTML(c.id)}"
        data-status="rejected">
        Tolak
      </button>
    </div>`;
}

/* =========================================================
   LAPORAN PLATFORM
========================================================= */

function renderReports() {
  const completed = orders.filter(
    o => o.status === "completed"
  );

  const subtotal = completed.reduce(
    (sum, o) => sum + Number(o.subtotal_amount || 0), 0
  );

  const shipping = completed.reduce(
    (sum, o) => sum + Number(o.shipping_cost || 0), 0
  );

  const total = completed.reduce(
    (sum, o) => sum + Number(o.total_amount || 0), 0
  );

  pageContent.innerHTML = `
    <div class="stats-grid">
      ${statCard(
        "Pesanan Selesai",
        completed.length,
        "▤",
        "Transaksi completed"
      )}

      ${statCard(
        "Subtotal Produk",
        rupiah(subtotal),
        "Rp",
        "Tidak termasuk ongkir"
      )}

      ${statCard(
        "Total Ongkir",
        rupiah(shipping),
        "↗",
        "Biaya pengiriman"
      )}

      ${statCard(
        "Total COD",
        rupiah(total),
        "Rp",
        "Subtotal ditambah ongkir"
      )}
    </div>

    <section class="panel">
      <div class="panel-header">
        <div>
          <h2>Riwayat Penjualan</h2>
          <p>Hanya pesanan dengan status selesai.</p>
        </div>
      </div>

      <div class="table-wrap">
        <table>
          <thead>
            <tr>
              <th>ID PESANAN</th>
              <th>PEMBELI</th>
              <th>SUBTOTAL</th>
              <th>ONGKIR</th>
              <th>TOTAL COD</th>
              <th>TANGGAL</th>
            </tr>
          </thead>
          <tbody>
            ${
              completed.map(o => `
                <tr>
                  <td>${escapeHTML(o.id)}</td>
                  <td>${escapeHTML(o.buyer_display)}</td>
                  <td>${rupiah(o.subtotal_amount)}</td>
                  <td>${rupiah(o.shipping_cost)}</td>
                  <td>${rupiah(o.total_amount)}</td>
                  <td>${escapeHTML(formatDate(o.created_at))}</td>
                </tr>
              `).join("") || emptyRow(6)
            }
          </tbody>
        </table>
      </div>
    </section>`;
}

/* =========================================================
   PENDAPATAN PLATFORM
========================================================= */

function renderRevenue() {
  const unpaid = commissions.filter(
    c => c.status === "unpaid"
  );

  const paid = commissions.filter(
    c => c.status === "paid"
  );

  const totalUnpaid = unpaid.reduce(
    (sum, c) => sum + Number(c.commission_amount || 0), 0
  );

  const totalPaid = paid.reduce(
    (sum, c) => sum + Number(c.commission_amount || 0), 0
  );

  const totalRevenue = totalUnpaid + totalPaid;

  pageContent.innerHTML = `
    <div class="stats-grid">
      ${statCard(
        "Total Pendapatan Platform",
        rupiah(totalRevenue),
        "Rp",
        "Seluruh biaya layanan tercatat"
      )}

      ${statCard(
        "Belum Disetorkan",
        rupiah(totalUnpaid),
        "!",
        "Masih harus dibayar penjual"
      )}

      ${statCard(
        "Sudah Diterima",
        rupiah(totalPaid),
        "✓",
        "Setoran diterima NAYORA"
      )}

      ${statCard(
        "Jumlah Transaksi",
        commissions.length,
        "▤",
        "Transaksi yang menghasilkan biaya layanan"
      )}
    </div>

    <section class="panel">
      <div class="panel-header">
        <div>
          <h2>Riwayat Pendapatan Platform</h2>
          <p>Biaya layanan 3% dihitung dari subtotal produk.</p>
        </div>
      </div>

      <div class="table-wrap">
        <table>
          <thead>
            <tr>
              <th>PENJUAL</th>
              <th>ID PESANAN</th>
              <th>SUBTOTAL PRODUK</th>
              <th>TARIF</th>
              <th>PENDAPATAN</th>
              <th>PERIODE</th>
              <th>STATUS</th>
            </tr>
          </thead>
          <tbody>
            ${
              commissions.map(c => `
                <tr>
                  <td>${escapeHTML(c.seller_name)}</td>
                  <td>${escapeHTML(c.order_id)}</td>
                  <td>${rupiah(c.subtotal_amount)}</td>
                  <td>${escapeHTML(c.commission_rate)}%</td>
                  <td>${rupiah(c.commission_amount)}</td>
                  <td>${escapeHTML(formatDate(c.period_month))}</td>
                  <td>${statusBadge(c.status)}</td>
                </tr>
              `).join("") || emptyRow(7)
            }
          </tbody>
        </table>
      </div>
    </section>`;
}

/* =========================================================
   SETORAN BIAYA LAYANAN
========================================================= */

function renderSettlements() {
  const unpaid = commissions.filter(
    c => c.status === "unpaid" && !c.settlement_id
  );

  const sellerIds = [...new Set(
    unpaid.map(c => c.seller_id)
  )];

  pageContent.innerHTML = `
    <section class="panel">
      <div class="panel-header">
        <div>
          <h2>Catat Setoran Penjual</h2>
          <p>Pilih penjual untuk melihat biaya layanan yang belum disetorkan.</p>
        </div>
      </div>

      <div class="form-group">
        <label for="settlementSeller">Pilih Penjual</label>
        <select id="settlementSeller" class="filter-select">
          <option value="">-- Pilih Penjual --</option>
          ${
            sellerIds.map(id => {
              const seller = sellers.find(s => s.id === id);
              return `
                <option value="${escapeHTML(id)}">
                  ${escapeHTML(seller?.name || "Penjual")}
                </option>`;
            }).join("")
          }
        </select>
      </div>

      <div id="unpaidCommissionList">
        <p class="stat-note">Pilih penjual terlebih dahulu.</p>
      </div>

      <div class="form-group">
        <label for="paymentReference">Referensi Pembayaran</label>
        <input id="paymentReference"
          class="search-input"
          placeholder="Contoh: Transfer BCA 001">
      </div>

      <div class="form-group">
        <label for="settlementNotes">Catatan</label>
        <textarea id="settlementNotes"
          class="search-input"
          rows="3"
          placeholder="Catatan tambahan (opsional)"></textarea>
      </div>

      <button class="btn btn-primary"
        id="saveSettlementBtn">
        Simpan Setoran
      </button>
    </section>

    <section class="panel">
      <div class="panel-header">
        <div>
          <h2>Riwayat Setoran</h2>
          <p>Setoran yang sudah dicatat oleh Admin.</p>
        </div>
      </div>

      <div class="table-wrap">
        <table>
          <thead>
            <tr>
              <th>PENJUAL</th>
              <th>JUMLAH</th>
              <th>TRANSAKSI</th>
              <th>REFERENSI</th>
              <th>WAKTU DITERIMA</th>
            </tr>
          </thead>
          <tbody>
            ${
              settlements.map(s => `
                <tr>
                  <td>${escapeHTML(s.seller_name)}</td>
                  <td>${rupiah(s.amount)}</td>
                  <td>${escapeHTML(s.commission_count)}</td>
                  <td>${escapeHTML(s.payment_reference || "-")}</td>
                  <td>${escapeHTML(formatDateTime(s.received_at))}</td>
                </tr>
              `).join("") || emptyRow(5)
            }
          </tbody>
        </table>
      </div>
    </section>`;

  $("settlementSeller").addEventListener("change", event => {
    renderUnpaidCommissions(event.target.value);
  });

  $("saveSettlementBtn").addEventListener("click", saveSettlement);
}

function renderUnpaidCommissions(sellerId) {
  const container = $("unpaidCommissionList");

  if (!sellerId) {
    container.innerHTML =
      `<p class="stat-note">Pilih penjual terlebih dahulu.</p>`;
    return;
  }

  const list = commissions.filter(c =>
    c.seller_id === sellerId &&
    c.status === "unpaid" &&
    !c.settlement_id
  );

  if (!list.length) {
    container.innerHTML = `
      <div class="info-box">
        Tidak ada biaya layanan yang menunggu setoran dari penjual ini.
      </div>`;
    return;
  }

  container.innerHTML = `
    <div class="form-group">
      <label>Pilih Transaksi yang Disetorkan</label>
      <div class="panel">
        ${
          list.map(c => `
            <label class="settlement-item">
              <input type="checkbox"
                class="commission-checkbox"
                value="${escapeHTML(c.id)}">
              <span>
                Pesanan ${escapeHTML(c.order_id)}
                <br>
                <small>${rupiah(c.commission_amount)}</small>
              </span>
            </label>
          `).join("")
        }
      </div>
    </div>
    <p id="settlementTotal" class="stat-note">
      Total dipilih: Rp0
    </p>`;

  container.querySelectorAll(".commission-checkbox")
    .forEach(checkbox => {
      checkbox.addEventListener("change", updateSettlementTotal);
    });
}

function updateSettlementTotal() {
  const selected = [
    ...document.querySelectorAll(".commission-checkbox:checked")
  ].map(input => input.value);

  const total = commissions
    .filter(c => selected.includes(c.id))
    .reduce((sum, c) => sum + Number(c.commission_amount || 0), 0);

  const label = $("settlementTotal");

  if (label) {
    label.textContent =
      `Total dipilih: ${rupiah(total)} (${selected.length} transaksi)`;
  }
}


async function saveSettlement() {
  const sellerId = $("settlementSeller")?.value;

  const selectedIds = [
    ...document.querySelectorAll(".commission-checkbox:checked")
  ].map(input => input.value);

  const reference = $("paymentReference")?.value.trim() || "";
  const notes = $("settlementNotes")?.value.trim() || "";

  if (!sellerId) {
    showToast("Pilih penjual terlebih dahulu.");
    return;
  }

  if (!selectedIds.length) {
    showToast("Pilih minimal satu transaksi.");
    return;
  }

  const total = commissions
    .filter(c => selectedIds.includes(c.id))
    .reduce(
      (sum, c) => sum + Number(c.commission_amount || 0),
      0
    );

  const confirmed = window.confirm(
    `Catat setoran sebesar ${rupiah(total)} dari penjual ini?`
  );

  if (!confirmed) return;

  const button = $("saveSettlementBtn");
  if (button) button.disabled = true;

  try {
    const { data, error } = await supabaseClient.rpc(
      "catat_setoran_biaya_layanan",
      {
        p_seller_id: sellerId,
        p_commission_ids: selectedIds,
        p_payment_reference: reference || null,
        p_notes: notes || null
      }
    );

    console.log("Seller ID:", sellerId);
    console.log("Commission IDs:", selectedIds);
    console.log("Hasil RPC:", data);
    console.log("Error RPC:", error);

    if (error) throw error;

    if (!data) {
      throw new Error(
        "Setoran tidak menghasilkan ID dari database."
      );
    }

    await loadAllData();
    renderPage("settlements");

    showToast("Setoran biaya layanan berhasil dicatat.");

  } catch (error) {
    console.error("Gagal mencatat setoran:", error);
    showToast(error.message || "Gagal mencatat setoran.");

  } finally {
    if (button) button.disabled = false;
  }
}


/* =========================================================
   UPDATE STATUS PENJUAL
========================================================= */

async function updateSellerStatus(sellerId, action) {
  const seller = sellers.find(s => s.id === sellerId);

  if (!seller || seller.status !== "Menunggu") return;

  const accepted = action === "approve";

  const confirmed = window.confirm(
    `${accepted ? "Setujui" : "Tolak"} pendaftaran ${seller.name}?`
  );

  if (!confirmed) return;

  const newStatus = accepted ? "approved" : "rejected";

  try {
    const { data, error } = await supabaseClient
      .from("profiles")
      .update({ seller_status: newStatus })
      .eq("id", sellerId)
      .eq("role", "seller")
      .select("id, seller_status");

    if (error) throw error;

    if (!data || data.length === 0) {
      showToast("Status tidak berubah. Periksa kebijakan RLS.");
      return;
    }

    await loadAllData();
    renderPage("approvals");

    showToast(
      accepted
        ? "Penjual berhasil disetujui."
        : "Pendaftaran penjual ditolak."
    );
  } catch (error) {
    console.error(error);
    showToast(error.message || "Gagal memperbarui status penjual.");
  }
}

/* =========================================================
   UPDATE PENGADUAN
========================================================= */

async function updateComplaint(id, status) {
  const complaint = complaints.find(c => c.id === id);

  if (!complaint) return;

  const note = $("complaintAdminNote")?.value.trim() || "";

  const labels = {
    in_review: "memproses",
    resolved: "menyelesaikan",
    rejected: "menolak"
  };

  if (!window.confirm(
    `Yakin ingin ${labels[status]} pengaduan ini?`
  )) return;

  try {
    const { error } = await supabaseClient
      .from("complaints")
      .update({
        status,
        admin_note: note || null,
        handled_by: currentAdmin.id,
        handled_at: new Date().toISOString(),
        updated_at: new Date().toISOString()
      })
      .eq("id", id);

    if (error) throw error;

    await loadComplaints();
    renderPage("complaints");

    showToast("Status pengaduan berhasil diperbarui.");
  } catch (error) {
    console.error(error);
    showToast(error.message || "Gagal memperbarui pengaduan.");
  }
}

/* =========================================================
   RENDER HALAMAN
========================================================= */

function renderPage(page) {
  if (!pageInfo[page]) page = "dashboard";

  currentPage = page;

  const [title, description] = pageInfo[page];

  pageTitle.textContent = title;
  breadcrumbTitle.textContent = title;
  pageDescription.textContent = description;

  document.querySelectorAll(".nav-item").forEach(button => {
    button.classList.toggle(
      "active",
      button.dataset.page === page
    );
  });

  if (page === "dashboard") {
    renderDashboard();

  } else if (page === "approvals") {
    renderApprovals();

  } else if (page === "buyers") {
    pageContent.innerHTML = renderSimpleTable(
      ["PEMBELI", "TANGGAL DAFTAR"],
      buyers.map(b => [
        personCell(b.name, b.email),
        escapeHTML(b.date)
      ]),
      "Daftar akun pembeli."
    );

  } else if (page === "sellers") {
    pageContent.innerHTML = renderSimpleTable(
      ["PENJUAL", "STATUS", "TANGGAL DAFTAR"],
      sellers.map(s => [
        personCell(s.name, s.email),
        statusBadge(s.status),
        escapeHTML(s.date)
      ]),
      "Daftar akun penjual."
    );

  } else if (page === "products") {
    pageContent.innerHTML = renderSimpleTable(
      ["PRODUK", "PENJUAL", "KATEGORI", "HARGA", "STOK"],
      products.map(p => [
        escapeHTML(p.nama_produk),
        escapeHTML(p.seller_name),
        escapeHTML(p.kategori),
        rupiah(p.harga),
        escapeHTML(p.stok)
      ]),
      "Admin memantau produk tanpa mengubah data penjual."
    );

  } else if (page === "orders") {
    pageContent.innerHTML = renderSimpleTable(
      ["ID PESANAN", "PEMBELI", "PENJUAL", "TOTAL COD", "PEMBAYARAN", "STATUS", "TANGGAL"],
      orders.map(o => [
        escapeHTML(o.id),
        escapeHTML(o.buyer_display),
        escapeHTML(o.seller_display),
        rupiah(o.total_amount),
        escapeHTML(o.payment_method || "COD"),
        statusBadge(o.status),
        escapeHTML(formatDate(o.created_at))
      ]),
      "Pantau pesanan dan status transaksi."
    );

  } else if (page === "complaints") {
    renderComplaints();

  } else if (page === "reports") {
    renderReports();

  } else if (page === "revenue") {
    renderRevenue();

  } else if (page === "settlements") {
    renderSettlements();
  }

  const genericSearch = $("genericSearch");

  if (genericSearch) {
    genericSearch.addEventListener("input", () => {
      const query = genericSearch.value.toLowerCase();

      document.querySelectorAll("#genericTableBody tr")
        .forEach(row => {
          row.style.display =
            row.textContent.toLowerCase().includes(query) ? "" : "none";
        });
    });
  }

 updateApprovalBadge();
$("sidebar")?.classList.remove("open");

// Aktifkan ikon setelah halaman selesai dirender
renderLucideIcons();
}
/* =========================================================
   NAVIGASI DAN AKSI
========================================================= */

document.addEventListener("click", async event => {
  const pageButton = event.target.closest("[data-page]");

  if (pageButton) {
    if (!currentAdmin || adminApp.hidden) return;

    renderPage(pageButton.dataset.page);
    return;
  }

  const actionButton = event.target.closest("[data-action]");

  if (!actionButton || !currentAdmin || adminApp.hidden) return;

  const action = actionButton.dataset.action;
  const id = actionButton.dataset.id;

  if (action === "approve" || action === "reject") {
    await updateSellerStatus(id, action);

  } else if (action === "complaint-detail") {
    showComplaintDetail(id);

  } else if (action === "complaint-update") {
    await updateComplaint(id, actionButton.dataset.status);
  }
});

/* =========================================================
   MENU MOBILE
========================================================= */

$("mobileMenu")?.addEventListener("click", () => {
  $("sidebar")?.classList.toggle("open");
});

/* =========================================================
   LOGOUT
========================================================= */

$("logoutBtn")?.addEventListener("click", async () => {
  if (!window.confirm("Yakin ingin keluar dari Admin NAYORA?")) {
    return;
  }

  const { error } = await supabaseClient.auth.signOut();

  if (error) {
    console.error(error);
    showToast("Logout gagal.");
    return;
  }

  profiles = [];
  buyers = [];
  sellers = [];
  products = [];
  orders = [];
  complaints = [];
  commissions = [];
  settlements = [];

  currentAdmin = null;

  showLogin();
  showToast("Berhasil logout.");
});

/* =========================================================
   TANGGAL
========================================================= */

if ($("currentDate")) {
  $("currentDate").textContent =
    new Intl.DateTimeFormat("id-ID", {
      day: "numeric",
      month: "long",
      year: "numeric"
    }).format(new Date());
}

/* =========================================================
   INISIALISASI
========================================================= */

showLogin();

verifyAdmin().then(allowed => {
  if (allowed) {
    renderPage("dashboard");
  }
});

/* =========================================================
   PERUBAHAN STATUS AUTENTIKASI
========================================================= */

supabaseClient.auth.onAuthStateChange((event, session) => {
  if (event === "SIGNED_OUT" || !session) {
    currentAdmin = null;
    showLogin();
  }
});
