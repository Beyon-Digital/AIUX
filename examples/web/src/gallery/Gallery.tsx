import type { ElementEvent } from "@beyond-digital/aiux-web/elements";
import { useEffect, useState } from "react";
import { elements, type GalleryElement } from "./elements.jsx";

type Theme = "light" | "dark";

const params = new URLSearchParams(window.location.search);
const selected = params.get("element");

function initialTheme(): Theme {
  const asked = params.get("theme");
  if (asked === "light" || asked === "dark") return asked;
  return window.matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light";
}

function href(element: string | null, theme: Theme): string {
  const next = new URLSearchParams({ ...(element ? { element } : {}), theme });
  return `?${next.toString()}`;
}

function Cases({
  element,
  onEvent,
}: {
  element: GalleryElement;
  onEvent: (event: ElementEvent) => void;
}) {
  const { id, View, cases } = element;

  return (
    <section className="gallery__element" aria-labelledby={`element-${id}`}>
      <h2 id={`element-${id}`}>{id}</h2>
      {cases.map((item) => (
        <figure key={item.name} className="gallery__case">
          <figcaption>{item.name}</figcaption>
          <div className={id === "chat" ? "gallery__stage gallery__stage--chat" : "gallery__stage"}>
            {View ? (
              <View data={item.data as never} onEvent={onEvent} />
            ) : (
              <p>No view is listed for this fixture.</p>
            )}
          </div>
        </figure>
      ))}
    </section>
  );
}

export default function Gallery() {
  const [theme, setTheme] = useState<Theme>(initialTheme);
  const [lastEvent, setLastEvent] = useState<ElementEvent>();
  const shown = selected ? elements.filter((element) => element.id === selected) : elements;

  // The element tokens follow `.dark`, and the system preference unless `.light`.
  useEffect(() => {
    const root = document.documentElement.classList;
    root.toggle("dark", theme === "dark");
    root.toggle("light", theme === "light");
  }, [theme]);

  const toggleTheme = () => {
    const next = theme === "dark" ? "light" : "dark";
    setTheme(next);
    window.history.replaceState(null, "", href(selected, next));
  };

  return (
    <div className="gallery">
      <header className="gallery__header">
        <h1>Element gallery</h1>
        <button type="button" aria-pressed={theme === "dark"} onClick={toggleTheme}>
          Dark theme
        </button>
      </header>
      <nav className="gallery__nav" aria-label="Elements">
        <a href={href(null, theme)} aria-current={selected ? undefined : "page"}>
          All elements
        </a>
        {elements.map(({ id }) => (
          <a key={id} href={href(id, theme)} aria-current={selected === id ? "page" : undefined}>
            {id}
          </a>
        ))}
      </nav>
      <main className="gallery__main">
        {shown.length > 0 ? (
          shown.map((element) => (
            <Cases key={element.id} element={element} onEvent={setLastEvent} />
          ))
        ) : (
          <p>
            No element is named {selected}. <a href={href(null, theme)}>Show all elements</a>
          </p>
        )}
      </main>
      <output className="gallery__event" aria-label="Last event">
        {lastEvent
          ? `${lastEvent.action} ${JSON.stringify(lastEvent.payload)}`
          : "No events yet"}
      </output>
    </div>
  );
}
