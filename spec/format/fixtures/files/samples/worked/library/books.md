---
unicord: 1
type: collection
id: "6b3e9e31-5e7e-4616-80a9-2150edf9883d"
name: books
title: Books
template: learning-and-work/books@1
item_title: Book
fields:
  author: {kind: text}
  year: {kind: count}
  format: {kind: choice, options: [print, ebook, audio]}
  length: {kind: quantity, dimension: [page, time]}
---
Books read or to read.
