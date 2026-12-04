// Draws a package's native depiction (depiction.json, the page Sileo and
// Irisin show) as its web depiction, so the two never disagree. A package's
// index.html loads this file and names itself in data-name and data-icon.
(function () {
  'use strict';
  var main = document.getElementById('depiction');
  if (!main) return;

  function element(tag, className, text) {
    var node = document.createElement(tag);
    if (className) node.className = className;
    if (text !== undefined) node.textContent = text;
    return node;
  }

  function escapeHTML(text) {
    return String(text).replace(/[&<>"']/g, function (c) {
      return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c];
    });
  }

  // The Markdown depictions use: paragraphs, "- " lists, **bold**, *italic*,
  // `code` and [links](https://…). Everything is escaped first.
  function inline(text) {
    return escapeHTML(text)
      .replace(/`([^`]+)`/g, '<code>$1</code>')
      .replace(/\*\*([^*]+)\*\*/g, '<strong>$1</strong>')
      .replace(/\*([^*]+)\*/g, '<em>$1</em>')
      .replace(/\[([^\]]+)\]\((https:\/\/[^)\s]+)\)/g, '<a href="$2">$1</a>');
  }

  function markdown(source) {
    var html = '';
    String(source).replace(/\r\n?/g, '\n').split(/\n{2,}/).forEach(function (block) {
      var lines = block.split('\n').filter(function (line) { return line.trim() !== ''; });
      if (!lines.length) return;
      if (lines.every(function (line) { return /^\s*[-*] /.test(line); })) {
        html += '<ul>' + lines.map(function (line) {
          return '<li>' + inline(line.replace(/^\s*[-*] /, '')) + '</li>';
        }).join('') + '</ul>';
      } else {
        html += '<p>' + lines.map(inline).join('<br>') + '</p>';
      }
    });
    return html;
  }

  function view(item) {
    switch (item && item.class) {
      case 'DepictionHeaderView': return element('h2', '', item.title || '');
      case 'DepictionSubheaderView': return element('h3', '', item.title || '');
      case 'DepictionLabelView': return element('p', 'label', item.text || '');
      case 'DepictionSeparatorView': return element('hr');
      case 'DepictionSpacerView': return element('div', 'spacer');
      case 'DepictionMarkdownView': {
        var box = element('div', 'markdown');
        box.innerHTML = markdown(item.markdown || '');
        return box;
      }
      case 'DepictionTableTextView': {
        var row = element('div', 'row');
        row.appendChild(element('span', 'row-title', item.title || ''));
        row.appendChild(element('span', 'row-text', item.text || ''));
        return row;
      }
      case 'DepictionImageView': {
        if (!/^https:\/\//.test(item.URL || '')) return null;
        var image = element('img', 'image');
        image.src = item.URL;
        image.alt = '';
        return image;
      }
      default: return null;
    }
  }

  function draw(doc) {
    if (doc.tintColor) document.documentElement.style.setProperty('--tint', doc.tintColor);
    main.textContent = '';

    var header = element('header');
    if (main.dataset.icon) {
      var icon = element('img', 'icon');
      icon.src = main.dataset.icon;
      icon.alt = '';
      header.appendChild(icon);
    }
    header.appendChild(element('h1', '', main.dataset.name || document.title));
    main.appendChild(header);

    var tabs = (doc.tabs || []).filter(function (tab) { return tab && tab.tabname; });
    var bar = element('nav', 'tabs');
    var panels = [];
    tabs.forEach(function (tab, index) {
      var button = element('button', '', tab.tabname);
      button.type = 'button';
      var panel = element('section');
      (tab.views || []).forEach(function (item) {
        var node = view(item);
        if (node) panel.appendChild(node);
      });
      button.addEventListener('click', function () { select(index); });
      bar.appendChild(button);
      panels.push({ button: button, panel: panel, name: tab.tabname.toLowerCase() });
      main.appendChild(panel);
    });
    if (tabs.length > 1) main.insertBefore(bar, main.children[1]);

    function select(index) {
      panels.forEach(function (entry, i) {
        entry.panel.hidden = i !== index;
        entry.button.classList.toggle('selected', i === index);
      });
      if (history.replaceState) history.replaceState(null, '', index ? '#' + panels[index].name : location.pathname);
    }
    var wanted = location.hash.slice(1).toLowerCase();
    var start = panels.findIndex(function (entry) { return entry.name === wanted; });
    select(start < 0 ? 0 : start);
  }

  fetch('depiction.json', { cache: 'no-cache' })
    .then(function (response) {
      if (!response.ok) throw new Error(response.status);
      return response.json();
    })
    .then(draw)
    .catch(function () {
      main.textContent = '';
      main.appendChild(element('p', 'label', 'This page could not be loaded. Open the package in Sileo or Irisin to see it.'));
    });
})();
