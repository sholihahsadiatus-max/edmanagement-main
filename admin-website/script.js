
/* ==================================================
   KONEKSI SUPABASE ED MANAGEMENT
================================================== */

const SUPABASE_URL =
  "https://cqzzrxeukcxkstdxfeiy.supabase.co";

const SUPABASE_PUBLISHABLE_KEY =
  "sb_publishable_forJiulthVcRmNGHfQUO1g_1DkiL3pq";

const supabaseClient = window.supabase.createClient(
  SUPABASE_URL,
  SUPABASE_PUBLISHABLE_KEY
);

/* ==================================================
   ELEMENT HTML
================================================== */

const pageContent = document.getElementById("pageContent");
const pageTitle = document.getElementById("pageTitle");
const pageDescription = document.getElementById("pageDescription");
const breadcrumbTitle = document.getElementById("breadcrumbTitle");
const approvalBadge = document.getElementById("approvalBadge");
const toast = document.getElementById("toast");

const loginPage = document.getElementById("loginPage");
const adminApp = document.getElementById("adminApp");
const loginForm = document.getElementById("loginForm");
const loginMessage = document.getElementById("loginMessage");
const loginButton = document.getElementById("loginBtn");

let currentPage = "dashboard";

let profiles = [];
let sellers = [];
let buyers = [];
let products = [];
let orders = [];

let currentAdmin = null;
let isLoading = false;

/* ==================================================
   INFORMASI HALAMAN
================================================== */

const pageInfo = {
  dashboard: [
    "Dashboard",
    "Pantau aktivitas marketplace ED Management."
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
    "Daftar penjual beserta status pendaftarannya."
  ],
  products: [
    "Data Produk",
    "Pantau produk yang tersedia di marketplace."
  ],
  orders: [
    "Data Pesanan",
    "Pantau pesanan dari pembeli."
  ],
  reports: [
    "Laporan Penjualan",
    "Ringkasan transaksi berdasarkan data Supabase."
  ]
};

/* ==================================================
   UTILITAS
================================================== */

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

function statusBadge(status) {
  const normalized = String(status || "").toLowerCase();

  let label = status || "Tidak diketahui";
  let className = "status-pending";

  if (
    ["approved", "disetujui", "aktif", "completed",
      "selesai", "confirmed", "processing"].includes(normalized)
  ) {
    className = "status-approved";
  } else if (
    ["rejected", "ditolak", "nonaktif", "cancelled",
      "dibatalkan"].includes(normalized)
  ) {
    className = "status-rejected";
  }

  return `
    <span class="status ${className}">
      ${escapeHTML(label)}
    </span>`;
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

function showLoading(message = "Memuat data...") {
  pageContent.innerHTML = `
    <section class="panel">
      <div class="empty-state">${escapeHTML(message)}</div>
    </section>`;
}

/* ==================================================
   STATUS PENJUAL
================================================== */

function getSellerStatus(profile) {
  const status = String(
    profile.seller_status || ""
  ).toLowerCase();

  if (status === "approved") return "Disetujui";
  if (status === "rejected") return "Ditolak";

  return "Menunggu";
}

function mapSeller(profile) {
  return {
    id: profile.id,
    name: profile.nama || "Tanpa nama",
    email: profile.email || "",
    date: formatDate(profile.created_at),
    status: getSellerStatus(profile)
  };
}

function getPendingCount() {
  return sellers.filter(
    seller => seller.status === "Menunggu"
  ).length;
}

function updateApprovalBadge() {
  if (!approvalBadge) return;

  const count = getPendingCount();

  approvalBadge.textContent = count;
  approvalBadge.style.display =
    count > 0 ? "inline-block" : "none";
}

/* ==================================================
   AUTENTIKASI ADMIN
================================================== */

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
    showLogin(
      "Profil tidak dapat dibaca. Periksa RLS profiles."
    );
    return false;
  }

  if (!profile || profile.role !== "admin") {
    await supabaseClient.auth.signOut();
    showLogin("Akun ini tidak memiliki akses admin.");
    return false;
  }

  currentAdmin = profile;

  document.getElementById("adminName").textContent =
    profile.nama || "Administrator";

  document.getElementById("adminEmailLabel").textContent =
    profile.email || user.email || "";

  showAdmin();

  const loaded = await loadAllData();

  if (!loaded) {
    showToast("Sebagian data gagal dimuat. Periksa Console.");
  }

  return true;
}

/* ==================================================
   LOGIN ADMIN
================================================== */

loginForm.addEventListener("submit", async event => {
  event.preventDefault();

  const email = document
    .getElementById("adminEmail")
    .value.trim();

  const password = document
    .getElementById("adminPassword")
    .value;

  loginButton.disabled = true;
  loginMessage.textContent = "";

  try {
    const { error } =
      await supabaseClient.auth.signInWithPassword({
        email,
        password
      });

    if (error) throw error;

    const allowed = await verifyAdmin();

    if (allowed) {
      renderPage("dashboard");
      showToast("Login admin berhasil.");
    }
  } catch (error) {
    console.error(error);
    showLogin(
      error.message || "Email atau password tidak sesuai."
    );
  } finally {
    loginButton.disabled = false;
  }
});

/* ==================================================
   MEMBACA DATA PROFILES
================================================== */

async function loadProfiles() {
  const { data, error } = await supabaseClient
    .from("profiles")
    .select("id, nama, email, role, seller_status, created_at")
    .order("created_at", { ascending: false });

  if (error) {
    console.error("Gagal membaca profiles:", error);
    return false;
  }

  profiles = data || [];

  buyers = profiles
    .filter(profile => profile.role === "buyer")
    .map(profile => ({
      id: profile.id,
      name: profile.nama || "Tanpa nama",
      email: profile.email || "",
      date: formatDate(profile.created_at)
    }));

  sellers = profiles
    .filter(profile => profile.role === "seller")
    .map(mapSeller);

  updateApprovalBadge();

  return true;
}

/* ==================================================
   MEMBACA DATA PRODUCTS
================================================== */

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
    console.error("Gagal membaca products:", error);
    return false;
  }

  products = (data || []).map(product => {
    const seller = sellers.find(
      item => item.id === product.seller_id
    );

    return {
      ...product,
      seller_name: seller?.name || "Penjual tidak ditemukan"
    };
  });

  return true;
}

/* ==================================================
   MEMBACA DATA ORDERS
================================================== */

async function loadOrders() {
  const { data, error } = await supabaseClient
    .from("orders")
    .select(`
      id,
      buyer_id,
      buyer_name,
      delivery_address,
      total_amount,
      status,
      items,
      created_at
    `)
    .order("created_at", { ascending: false });

  if (error) {
    console.error("Gagal membaca orders:", error);
    return false;
  }

  orders = (data || []).map(order => {
    const items = Array.isArray(order.items)
      ? order.items
      : [];

    const productNames = items
      .map(item => item.name || "Produk")
      .join(", ");

    return {
      ...order,
      product_names: productNames || "-",
      buyer_display:
        order.buyer_name ||
        buyers.find(b => b.id === order.buyer_id)?.name ||
        "Pembeli"
    };
  });

  return true;
}

/* ==================================================
   MEMUAT SEMUA DATA
================================================== */

async function loadAllData() {
  if (isLoading) return false;

  isLoading = true;

  try {
    const profileLoaded = await loadProfiles();

    if (!profileLoaded) return false;

    // Products membutuhkan daftar penjual.
    const productLoaded = await loadProducts();

    // Orders membutuhkan daftar pembeli.
    const orderLoaded = await loadOrders();

    console.log("Jumlah pembeli:", buyers.length);
    console.log("Jumlah penjual:", sellers.length);
    console.log("Jumlah produk:", products.length);
    console.log("Jumlah pesanan:", orders.length);

    return productLoaded && orderLoaded;
  } finally {
    isLoading = false;
  }
}

/* ==================================================
   KARTU STATISTIK
================================================== */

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

/* ==================================================
   DASHBOARD
================================================== */

function renderDashboard() {
  const approvedSellers = sellers.filter(
    seller => seller.status === "Disetujui"
  ).length;

  const pendingSellers = getPendingCount();

  pageContent.innerHTML = `
    <div class="stats-grid">

      ${statCard(
        "Total Pembeli",
        buyers.length,
        "♙",
        "Data dari Supabase"
      )}

      ${statCard(
        "Penjual Disetujui",
        approvedSellers,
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
        "Pesanan marketplace"
      )}

    </div>

    <section class="panel">
      <div class="panel-header">
        <div>
          <h2>Pendaftaran Penjual Terbaru</h2>
          <p>Data penjual dari Supabase.</p>
        </div>

        <button class="btn btn-primary" data-page="approvals">
          Lihat Semua →
        </button>
      </div>

      <div class="table-wrap">
        <table>
          <thead>
            <tr>
              <th>CALON PENJUAL</th>
              <th>TANGGAL DAFTAR</th>
              <th>STATUS</th>
              <th>TINDAKAN</th>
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
                    <td>
                      <button class="btn btn-light"
                        data-page="approvals">
                        Periksa
                      </button>
                    </td>
                  </tr>
                `).join("")
              ||
              `<tr>
                <td colspan="4" class="empty-state">
                  Tidak ada pendaftaran yang menunggu.
                </td>
              </tr>`
            }
          </tbody>
        </table>
      </div>

      <div class="panel-footer">
        <span>${pendingSellers} menunggu persetujuan</span>
        <span>Data Supabase</span>
      </div>
    </section>

    <div class="quick-grid">
      <div class="quick-card">
        <h3>Persetujuan Penjual</h3>
        <p>Periksa pendaftaran penjual sebelum memberikan akses berjualan.</p>
        <button class="btn btn-primary" data-page="approvals">
          Buka Persetujuan
        </button>
      </div>

      <div class="quick-card">
        <h3>Data Marketplace</h3>
        <p>Lihat data pembeli dan penjual.</p>
        <button class="btn btn-light" data-page="buyers">
          Lihat Pembeli
        </button>
      </div>
    </div>`;
}

/* ==================================================
   PERSETUJUAN PENJUAL
================================================== */

function renderApprovals() {
  pageContent.innerHTML = `
    <section class="panel">
      <div class="panel-header">
        <div>
          <h2>Daftar Pendaftaran Penjual</h2>
          <p>Persetujuan diperbarui ke Supabase.</p>
        </div>

        <div class="panel-actions">
          <input id="searchInput"
            class="search-input"
            placeholder="Cari nama atau email...">

          <select id="statusFilter" class="filter-select">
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
              <th>CALON PENJUAL</th>
              <th>TANGGAL DAFTAR</th>
              <th>STATUS</th>
              <th>TINDAKAN</th>
            </tr>
          </thead>

          <tbody id="sellerTableBody"></tbody>
        </table>
      </div>

      <div class="panel-footer">
        <span id="sellerCount"></span>
        <span>Data Supabase</span>
      </div>
    </section>`;

  const searchInput = document.getElementById("searchInput");
  const statusFilter = document.getElementById("statusFilter");

  function updateTable() {
    const query = searchInput.value.toLowerCase().trim();
    const filter = statusFilter.value;

    const filtered = sellers.filter(seller => {
      const text =
        `${seller.name} ${seller.email}`.toLowerCase();

      return text.includes(query) &&
        (filter === "Semua" || seller.status === filter);
    });

    document.getElementById("sellerTableBody").innerHTML =
      filtered.map(seller => `
        <tr>
          <td>${personCell(seller.name, seller.email)}</td>
          <td>${escapeHTML(seller.date)}</td>
          <td>${statusBadge(seller.status)}</td>
          <td>
            ${
              seller.status === "Menunggu"
                ? `
                  <div class="actions">
                    <button class="btn btn-success"
                      data-action="approve"
                      data-id="${escapeHTML(seller.id)}">
                      Setujui
                    </button>

                    <button class="btn btn-danger"
                      data-action="reject"
                      data-id="${escapeHTML(seller.id)}">
                      Tolak
                    </button>
                  </div>
                `
                : `<span class="stat-note">Tidak ada tindakan</span>`
            }
          </td>
        </tr>
      `).join("") ||
      `<tr>
        <td colspan="4" class="empty-state">
          Data tidak ditemukan.
        </td>
      </tr>`;

    document.getElementById("sellerCount").textContent =
      `${filtered.length} data ditampilkan · ${getPendingCount()} menunggu`;
  }

  searchInput.addEventListener("input", updateTable);
  statusFilter.addEventListener("change", updateTable);

  updateTable();
}

/* ==================================================
   TABEL UMUM
================================================== */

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
                ? rows.map(row =>
                    `<tr>${row.map(cell =>
                      `<td>${cell}</td>`
                    ).join("")}</tr>`
                  ).join("")
                : `<tr>
                    <td colspan="${headers.length}" class="empty-state">
                      Belum ada data.
                    </td>
                  </tr>`
            }
          </tbody>
        </table>
      </div>
    </section>`;
}

/* ==================================================
   RENDER HALAMAN
================================================== */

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
      "Data pembeli dari Supabase."
    );

  } else if (page === "sellers") {
    pageContent.innerHTML = renderSimpleTable(
      ["PENJUAL", "STATUS", "TANGGAL DAFTAR"],
      sellers.map(s => [
        personCell(s.name, s.email),
        statusBadge(s.status),
        escapeHTML(s.date)
      ]),
      "Data penjual dari Supabase."
    );

  } else if (page === "products") {
    pageContent.innerHTML = renderSimpleTable(
      ["NAMA PRODUK", "PENJUAL", "KATEGORI", "HARGA", "STOK"],
      products.map(p => [
        escapeHTML(p.nama_produk),
        escapeHTML(p.seller_name),
        escapeHTML(p.kategori),
        rupiah(p.harga),
        escapeHTML(p.stok)
      ]),
      "Data produk dari Supabase."
    );

  } else if (page === "orders") {
    pageContent.innerHTML = renderSimpleTable(
      ["ID PESANAN", "PEMBELI", "PRODUK", "TOTAL", "STATUS", "TANGGAL"],
      orders.map(o => [
        escapeHTML(o.id),
        escapeHTML(o.buyer_display),
        escapeHTML(o.product_names),
        rupiah(o.total_amount),
        statusBadge(o.status),
        escapeHTML(formatDate(o.created_at))
      ]),
      "Data pesanan dari Supabase."
    );

  } else if (page === "reports") {
    const completedOrders = orders.filter(
      order => String(order.status).toLowerCase() === "completed"
    );

    const totalRevenue = completedOrders.reduce(
      (sum, order) => sum + Number(order.total_amount || 0),
      0
    );

    pageContent.innerHTML = `
      <div class="stats-grid">
        ${statCard(
          "Pesanan Selesai",
          completedOrders.length,
          "▤",
          "Status completed"
        )}

        ${statCard(
          "Total Penjualan",
          rupiah(totalRevenue),
          "Rp",
          "Dari pesanan selesai"
        )}
      </div>

      <section class="panel">
        <div class="panel-header">
          <div>
            <h2>Ringkasan Penjualan</h2>
            <p>Data pesanan selesai dari Supabase.</p>
          </div>
        </div>

        <div class="table-wrap">
          <table>
            <thead>
              <tr>
                <th>ID PESANAN</th>
                <th>PEMBELI</th>
                <th>TOTAL</th>
                <th>TANGGAL</th>
              </tr>
            </thead>

            <tbody>
              ${
                completedOrders.map(o => `
                  <tr>
                    <td>${escapeHTML(o.id)}</td>
                    <td>${escapeHTML(o.buyer_display)}</td>
                    <td>${rupiah(o.total_amount)}</td>
                    <td>${escapeHTML(formatDate(o.created_at))}</td>
                  </tr>
                `).join("")
                ||
                `<tr>
                  <td colspan="4" class="empty-state">
                    Belum ada pesanan selesai.
                  </td>
                </tr>`
              }
            </tbody>
          </table>
        </div>
      </section>`;
  }

  const genericSearch = document.getElementById("genericSearch");

  if (genericSearch) {
    genericSearch.addEventListener("input", () => {
      const query = genericSearch.value.toLowerCase();

      document.querySelectorAll("#genericTableBody tr").forEach(row => {
        row.style.display =
          row.textContent.toLowerCase().includes(query) ? "" : "none";
      });
    });
  }

  updateApprovalBadge();
  document.getElementById("sidebar")?.classList.remove("open");
}

/* ==================================================
   UPDATE STATUS PENJUAL
================================================== */

async function updateSellerStatus(sellerId, action) {
  const seller = sellers.find(s => s.id === sellerId);

  if (!seller || seller.status !== "Menunggu") return;

  const accepted = action === "approve";

  const confirmed = window.confirm(
    `${accepted ? "Setujui" : "Tolak"} pendaftaran ${seller.name}?`
  );

  if (!confirmed) return;

  const newStatus = accepted ? "approved" : "rejected";

  const { data, error } = await supabaseClient
    .from("profiles")
    .update({ seller_status: newStatus })
    .eq("id", sellerId)
    .eq("role", "seller")
    .select("id, seller_status");

  if (error) {
    console.error(error);
    showToast("Gagal memperbarui status. Periksa RLS.");
    return;
  }

  if (!data || data.length === 0) {
    showToast(
      "Tidak ada data diperbarui. Periksa kebijakan UPDATE RLS."
    );
    return;
  }

  const loaded = await loadAllData();

  if (!loaded) {
    showToast("Status berubah, tetapi data gagal dimuat ulang.");
    return;
  }

  renderPage(currentPage);

  showToast(
    accepted
      ? "Penjual berhasil disetujui."
      : "Pendaftaran penjual berhasil ditolak."
  );
}

/* ==================================================
   NAVIGASI DAN AKSI
================================================== */

document.addEventListener("click", async event => {
  const pageButton = event.target.closest("[data-page]");

  if (pageButton) {
    if (adminApp.hidden) return;

    renderPage(pageButton.dataset.page);
    return;
  }

  const actionButton = event.target.closest("[data-action]");

  if (actionButton) {
    if (adminApp.hidden) return;

    await updateSellerStatus(
      actionButton.dataset.id,
      actionButton.dataset.action
    );
  }
});

/* ==================================================
   MENU MOBILE
================================================== */

document.getElementById("mobileMenu")?.addEventListener("click", () => {
  document.getElementById("sidebar")?.classList.toggle("open");
});

/* ==================================================
   LOGOUT
================================================== */

document.getElementById("logoutBtn")?.addEventListener(
  "click",
  async () => {
    const confirmed = window.confirm(
      "Yakin ingin keluar dari panel admin?"
    );

    if (!confirmed) return;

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
    currentAdmin = null;

    showLogin();
    showToast("Berhasil logout.");
  }
);

/* ==================================================
   TANGGAL DAN INISIALISASI
================================================== */

const currentDate = document.getElementById("currentDate");

if (currentDate) {
  currentDate.textContent = new Intl.DateTimeFormat("id-ID", {
    day: "numeric",
    month: "long",
    year: "numeric"
  }).format(new Date());
}

showLogin();

verifyAdmin().then(allowed => {
  if (allowed) {
    renderPage("dashboard");
  }
});

/* ==================================================
   PERUBAHAN STATUS AUTENTIKASI
================================================== */

supabaseClient.auth.onAuthStateChange((event, session) => {
  if (event === "SIGNED_OUT" || !session) {
    currentAdmin = null;
    showLogin();
  }
});
