(() => {
  const form = document.querySelector("[data-note]");
  const note = form ? form.querySelector("textarea[name=message]") : null;
  const send = form ? form.querySelector("[type=submit]") : null;
  const endpoint = form ? form.getAttribute("data-note") : "";
  if (!form || !note || !send || !endpoint) return;

  const idle = "Send";
  let reportUrl = "";

  const setControl = (text, { busy = false } = {}) => {
    send.textContent = text;
    send.disabled = busy;
    send.setAttribute("aria-busy", busy ? "true" : "false");
  };

  note.addEventListener("input", () => {
    reportUrl = "";
    if (!send.disabled && send.textContent !== idle) setControl(idle);
  });

  form.addEventListener("submit", async (event) => {
    event.preventDefault();
    if (reportUrl) {
      window.open(reportUrl, "_blank", "noopener");
      return;
    }
    const message = note.value.trim();
    if (message.length < 2) {
      setControl("Write a short note.");
      return;
    }
    setControl("Sending…", { busy: true });
    try {
      const res = await fetch(endpoint, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          message,
          website: form.website ? form.website.value : "",
        }),
      });
      const body = await res.json().catch(() => ({}));
      if (!res.ok) throw new Error("send");
      note.value = "";
      const url =
        typeof body.url === "string" &&
        /^https:\/\/github\.com\/pratham-commits\/hestia\/issues\/\d+$/.test(
          body.url,
        )
          ? body.url
          : "";
      if (url) {
        reportUrl = url;
        setControl("Open the report");
      } else {
        setControl("Sent.");
      }
    } catch {
      setControl("Could not send.");
    }
  });
})();
