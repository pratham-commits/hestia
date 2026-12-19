(() => {
  const form = document.querySelector("[data-note]");
  const note = form ? form.querySelector("textarea[name=message]") : null;
  const send = form ? form.querySelector("[type=submit]") : null;
  const report = form ? form.querySelector("[data-report]") : null;
  const endpoint = form ? form.getAttribute("data-note") : "";
  if (!form || !note || !send || !endpoint) return;

  const idle = "Send";
  const issueUrl =
    /^https:\/\/github\.com\/pratham-commits\/hestia\/issues\/\d+$/;

  const setControl = (text, { busy = false } = {}) => {
    send.textContent = text;
    send.disabled = busy;
    send.setAttribute("aria-busy", busy ? "true" : "false");
  };

  const hideReport = () => {
    if (!report) return;
    report.hidden = true;
    report.removeAttribute("href");
  };

  const showReport = (url) => {
    if (!report) return;
    report.href = url;
    report.hidden = false;
  };

  note.addEventListener("input", () => {
    if (!send.disabled && send.textContent !== idle) setControl(idle);
  });

  form.addEventListener("submit", async (event) => {
    event.preventDefault();
    hideReport();
    const message = note.value.trim();
    if (message.length < 2) {
      setControl(idle);
      note.reportValidity();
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
      setControl(idle);
      const url = typeof body.url === "string" && issueUrl.test(body.url) ? body.url : "";
      if (url) {
        showReport(url);
        window.open(url, "_blank", "noopener");
      }
    } catch {
      setControl("Could not send.");
    }
  });
})();
