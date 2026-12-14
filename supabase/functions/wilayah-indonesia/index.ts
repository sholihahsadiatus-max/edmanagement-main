
const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

Deno.serve(async (req: Request) => {
  // Menangani permintaan CORS dari Flutter Web
  if (req.method === "OPTIONS") {
    return new Response("ok", {
      headers: corsHeaders,
    });
  }

  try {
    if (req.method !== "POST") {
      return new Response(
        JSON.stringify({ error: "Method tidak diizinkan." }),
        {
          status: 405,
          headers: {
            ...corsHeaders,
            "Content-Type": "application/json",
          },
        },
      );
    }

    const body = await req.json();
    const endpoint = body.endpoint;

    // Membatasi endpoint yang boleh diakses
    const polaEndpoint =
      /^(provinces|regencies\/[0-9.]+|districts\/[0-9.]+|villages\/[0-9.]+)$/;

    if (typeof endpoint !== "string" || !polaEndpoint.test(endpoint)) {
      return new Response(
        JSON.stringify({ error: "Endpoint wilayah tidak valid." }),
        {
          status: 400,
          headers: {
            ...corsHeaders,
            "Content-Type": "application/json",
          },
        },
      );
    }

    const url = `https://wilayah.id/api/${endpoint}.json`;

    const response = await fetch(url);

    if (!response.ok) {
      throw new Error(`API wilayah gagal: ${response.status}`);
    }

    const data = await response.json();

    return new Response(JSON.stringify(data), {
      status: 200,
      headers: {
        ...corsHeaders,
        "Content-Type": "application/json",
      },
    });
  } catch (error) {
    console.error("Kesalahan mengambil wilayah:", error);

    return new Response(
      JSON.stringify({
        error: "Gagal mengambil data wilayah Indonesia.",
      }),
      {
        status: 500,
        headers: {
          ...corsHeaders,
          "Content-Type": "application/json",
        },
      },
    );
  }
});
